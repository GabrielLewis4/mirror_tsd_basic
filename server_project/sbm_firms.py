# ============================================================
# sbm_firms.py
#
# Fit a Stochastic Block Model (SBM) on the worker flow graph
# derived from a-ordningen monthly data and visualise the result.
#
# Graph definition:
#   Nodes  = virksomhet (establishment) IDs (lopenr_virksomhet)
#   Edges  = directed worker flows: A -> B means a worker left
#            virksomhet A in month t and joined virksomhet B in month t+1
#            (primary job, employed: arb_hovedarbeid == 1,
#             arb_arbmark_status == 1)
#   Weight = number of workers making that transition (parallel edges)
#
# Pipeline:
#   1. compute_flows.R  — reads raw parquets via DuckDB,
#                         writes flows_virk_occ.parquet
#   2. (this script)    — builds graph, fits SBM, writes outputs
#   3. sbm_firms_validate.py  — optional: validates recovery against
#                               planted types (synthetic data only)
#
# Usage:
#   cd server_project
#   Rscript --vanilla compute_flows.R   # Step 1
#   conda activate mirror_tsd
#   python sbm_firms.py                 # Steps 2-4
# ============================================================

import sys
from pathlib import Path

import pyarrow.parquet as pq

# ---- Paths (all relative to this script's location = server_project/) ------
_HERE       = Path(__file__).parent
DATA_SOURCE = "synthetic_data"   # synthetic_data (local dev) or data (TSD server)

OUTPUT_DIR  = _HERE / "output/tables-and-figures"
FLOWS_CACHE = _HERE / DATA_SOURCE / "processed/flows_virk_occ.parquet"

# RGBA colours: index 0 = block 0 (steel blue), 1 = block 1 (orange),
#               2 = block 2 (green), 3+ = fallback (grey)
PALETTE = [
    [0.22, 0.49, 0.72, 1.0],
    [0.96, 0.50, 0.19, 1.0],
    [0.17, 0.63, 0.17, 1.0],
    [0.60, 0.60, 0.60, 1.0],
]


# ==== STEP 2: BUILD GRAPH-TOOL DIRECTED GRAPH ================================

def build_graph(flows_cache: Path):
    """Load flows parquet and construct a graph_tool directed multigraph.

    Each worker transition is represented as a separate (parallel) edge so the
    SBM sees the correct multiplicity. The pair's total worker count is stored
    on every parallel edge as 'weight' so visualisation pen-width scaling works.
    """
    import graph_tool.all as gt

    flows = pq.read_table(flows_cache).to_pydict()
    n_pairs = len(flows["virksomhet_from"])

    if n_pairs == 0:
        print("No flows found. Cannot build graph.")
        sys.exit(1)

    n_transitions = sum(flows["weight"])

    node_ids_from = flows["virksomhet_from"]
    node_ids_to   = flows["virksomhet_to"]
    nodes = sorted(set(node_ids_from) | set(node_ids_to))
    print(f"Graph: {len(nodes)} nodes (virksomhets), "
          f"{n_transitions} worker transitions across {n_pairs} directed pairs")

    g = gt.Graph(directed=True)
    g.add_vertex(len(nodes))

    vprop_id = g.new_vertex_property("string")
    node_to_v = {}
    for i, node in enumerate(nodes):
        v = g.vertex(i)
        vprop_id[v] = node
        node_to_v[node] = v
    g.vertex_properties["node_id"] = vprop_id

    # Add w parallel edges per virksomhet pair — one per worker transition.
    # Store the pair total on each parallel edge so per-edge weight queries in
    # visualisation return the aggregated pair count, not 1.
    eprop_weight = g.new_edge_property("int")
    for from_, to_, w in zip(node_ids_from, node_ids_to, flows["weight"]):
        src, tgt = node_to_v[from_], node_to_v[to_]
        for _ in range(int(w)):
            eprop_weight[g.add_edge(src, tgt)] = int(w)
    g.edge_properties["weight"] = eprop_weight

    return g, nodes


# ==== STEP 3: FIT SBM ========================================================

N_BURNIN_WAIT = 1000    # mcmc_equilibrate 'wait' for burn-in (sweeps with no improvement)
N_SAMPLES     = 3000   # posterior samples to collect after burn-in


def fit_sbm(g):
    """Fit degree-corrected directed SBM via Bayesian MCMC.

    1. Initialise from the MDL minimum (good starting partition, shorter burn-in).
    2. Burn in: mcmc_equilibrate with multiflip moves so block count can vary.
    3. Collect N_SAMPLES partitions from the posterior.
    4. Return a BlockState at the maximum a posteriori (MAP) partition,
       found via PartitionModeState over the collected samples.
    """
    import graph_tool.all as gt

    print("Fitting degree-corrected directed SBM (Bayesian MCMC)...")

    # Initialise from MDL minimum for a good starting partition.
    print("  Initialising from MDL minimum...")
    state = gt.minimize_blockmodel_dl(g, state_args=dict(deg_corr=True))
    dl0   = state.entropy()
    b0    = state.get_blocks()
    print(f"  Initial state: {len(set(int(b0[v]) for v in g.vertices()))} blocks, "
          f"DL={dl0:.2f}")

    # Burn-in: equilibrate the chain; multiflip moves allow block count to change.
    print(f"  Burn-in (wait={N_BURNIN_WAIT} stable sweeps)...")
    gt.mcmc_equilibrate(
        state,
        wait=N_BURNIN_WAIT,
        multiflip=True, mcmc_args=dict(niter=10),
    )

    # Collect posterior samples.
    print(f"  Sampling {N_SAMPLES} partitions from posterior...")
    bs: list = []

    def _collect(s):
        bs.append(s.b.a.copy())

    gt.mcmc_equilibrate(
        state,
        force_niter=N_SAMPLES,
        multiflip=True, mcmc_args=dict(niter=10),
        callback=_collect,
    )

    # Aggregate: find MAP partition.
    print("  Computing MAP partition from posterior samples...")
    pmode = gt.PartitionModeState(bs, converge=True)
    b_map = pmode.get_max(g)

    state_map = gt.BlockState(g, b=b_map, deg_corr=True)
    n_blocks  = len(set(int(b_map[v]) for v in g.vertices()))
    print(f"  MAP: {n_blocks} blocks  |  Description length: {state_map.entropy():.2f}")
    return state_map


# ==== STEP 4: OUTPUT =========================================================

def write_results(g, state, output_dir: Path) -> None:
    """Save block assignments CSV and print console summary."""
    output_dir.mkdir(parents=True, exist_ok=True)

    b        = state.get_blocks()
    vprop_id = g.vertex_properties["node_id"]

    # --- Block membership table ---
    rows = [(vprop_id[v], int(b[v])) for v in g.vertices()]
    rows.sort(key=lambda r: (r[1], r[0]))

    csv_path = output_dir / "sbm_node_blocks.csv"
    with open(csv_path, "w") as f:
        f.write("node_id,block\n")
        for node_id, block in rows:
            f.write(f"{node_id},{block}\n")
    print(f"Block assignments written to {csv_path}")

    # --- Console summary ---
    n_blocks = len(set(int(b[v]) for v in g.vertices()))
    print(f"\nBlock summary: {len(rows)} virksomhets assigned to {n_blocks} blocks")
    block_counts: dict[int, int] = {}
    for _, blk in rows:
        block_counts[blk] = block_counts.get(blk, 0) + 1
    for blk in sorted(block_counts):
        print(f"  block {blk}: {block_counts[blk]} virksomhets")


# ==== STEP 4b: FORCE-DIRECTED NETWORK COLOURED BY RECOVERED BLOCK ============

def plot_block_network(g, state, output_dir: Path) -> None:
    """Force-directed network drawing coloured by recovered SBM block.

    Parallel edges (one per worker transition) are collapsed into a single
    edge per directed virksomhet pair; edge width reflects total flow.
    """
    import graph_tool.all as gt
    from collections import Counter

    b = state.get_blocks()

    raw_blocks = sorted({int(b[v]) for v in g.vertices()})
    blk_to_idx = {blk: i for i, blk in enumerate(raw_blocks)}

    # Block assignments and total degree (from multigraph g) indexed by int.
    b_list   = [int(b[g.vertex(i)]) for i in range(g.num_vertices())]
    deg_list = [g.vertex(i).in_degree() + g.vertex(i).out_degree()
                for i in range(g.num_vertices())]
    max_deg  = max(deg_list) if deg_list else 1

    # Condense parallel edges: count transitions per directed pair.
    pair_counts = Counter(
        (int(e.source()), int(e.target())) for e in g.edges()
    )
    max_w = max(pair_counts.values()) if pair_counts else 1

    # Build display graph with one edge per pair and integer weight.
    g_d = gt.Graph(directed=True)
    g_d.add_vertex(g.num_vertices())

    eprop_w = g_d.new_edge_property("int")
    for (src, tgt), count in sorted(pair_counts.items()):
        eprop_w[g_d.add_edge(src, tgt)] = count
    g_d.edge_properties["weight"] = eprop_w

    # Vertex visual properties (size proportional to total flow in multigraph g).
    vprop_fill = g_d.new_vertex_property("vector<double>")
    vprop_size = g_d.new_vertex_property("double")
    for v in g_d.vertices():
        i             = int(v)
        idx           = blk_to_idx[b_list[i]]
        vprop_fill[v] = PALETTE[idx % (len(PALETTE) - 1)]
        vprop_size[v] = 8 + 20 * deg_list[i] / max_deg

    # Edge visual properties (width and alpha proportional to transition count).
    eprop_pen   = g_d.new_edge_property("double")
    eprop_color = g_d.new_edge_property("vector<double>")
    for e in g_d.edges():
        frac           = eprop_w[e] / max_w
        eprop_pen[e]   = 0.5 + 4.0 * frac
        src_idx        = blk_to_idx[b_list[int(e.source())]]
        base           = PALETTE[src_idx % (len(PALETTE) - 1)]
        eprop_color[e] = base[:3] + [0.25 + 0.55 * frac]

    # sfdp layout: edge weight pulls connected nodes closer.
    pos = gt.sfdp_layout(g_d, eweight=eprop_w, cooling_step=0.95, max_iter=1000)

    pdf_path = output_dir / "sbm_block_network.pdf"
    gt.graph_draw(
        g_d,
        pos=pos,
        vertex_fill_color=vprop_fill,
        vertex_size=vprop_size,
        vertex_color=[0.15, 0.15, 0.15, 0.9],
        edge_pen_width=eprop_pen,
        edge_color=eprop_color,
        output_size=(900, 900),
        output=str(pdf_path),
    )
    print(f"Block network drawing written to {pdf_path}")


# ==== MAIN ===================================================================

def main():
    if not FLOWS_CACHE.exists():
        print(
            f"ERROR: {FLOWS_CACHE} not found.\n"
            "Run compute_flows.R first:\n"
            "  Rscript --vanilla compute_flows.R",
            file=sys.stderr,
        )
        sys.exit(1)

    g, _ = build_graph(FLOWS_CACHE)
    state = fit_sbm(g)
    write_results(g, state, OUTPUT_DIR)
    plot_block_network(g, state, OUTPUT_DIR)


if __name__ == "__main__":
    main()
