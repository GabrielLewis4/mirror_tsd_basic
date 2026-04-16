# ============================================================
# sbm_firms_validate.py
#
# Validate SBM block recovery against planted virksomhet types.
# Reads the CSV outputs of sbm_firms.py — does NOT re-fit the
# SBM and does NOT require graph-tool.
#
# Only meaningful on synthetic data where virk_types.csv exists.
# On real data the contingency step is silently skipped; block
# flow density is always produced.
#
# Usage:
#   cd server_project
#   python sbm_firms.py            # fit first
#   python sbm_firms_validate.py   # then validate
# ============================================================

import sys
from collections import defaultdict
from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np
import pyarrow.parquet as pq

# ---- Paths ------------------------------------------------------------------
_HERE           = Path(__file__).parent
DATA_SOURCE     = "synthetic_data"   # synthetic_data (local dev) or data (TSD server)

OUTPUT_DIR      = _HERE / "output/tables-and-figures"
FLOWS_CACHE     = _HERE / DATA_SOURCE / "processed/flows_virk_occ.parquet"
VIRK_TYPES_PATH = _HERE / DATA_SOURCE / "virk_types.csv"
BLOCKS_CSV      = OUTPUT_DIR / "sbm_node_blocks.csv"


# ==== LOADERS ================================================================

def _load_blocks(blocks_csv: Path) -> dict[str, int]:
    """Return {virksomhet_id: recovered_block} from sbm_node_blocks.csv."""
    blocks: dict[str, int] = {}
    with open(blocks_csv) as f:
        next(f)  # skip header
        for line in f:
            node_id, block = line.strip().split(",")
            blocks[node_id] = int(block)
    return blocks


def _load_virk_types(virk_types_path: Path) -> dict[str, int]:
    """Return {virksomhet_id: planted_type_int} from virk_types.csv, or {} if absent."""
    if not virk_types_path.exists():
        return {}
    types: dict[str, int] = {}
    with open(virk_types_path) as f:
        next(f)  # skip header
        for line in f:
            vid, vtype = line.strip().split(",")
            types[vid] = int(vtype)
    return types


# ==== STEP 5: CONTINGENCY TABLE + HEATMAP ====================================

def compare_blocks(blocks: dict[str, int],
                   virk_types: dict[str, int],
                   output_dir: Path) -> None:
    """Print contingency table and save contingency_heatmap.pdf.

    blocks     — {virksomhet_id: recovered_block} from sbm_node_blocks.csv
    virk_types — {virksomhet_id: planted_type}    from virk_types.csv
    """
    counts: dict[tuple[int, int], int] = defaultdict(int)
    for virk_id, blk in blocks.items():
        true_type = virk_types.get(virk_id)
        if true_type is not None:
            counts[(true_type, blk)] += 1

    if not counts:
        print("(No virksomhets matched between blocks and virk_types; skipping heatmap.)")
        return

    planted_types    = sorted({t for t, _ in counts})
    recovered_blocks = sorted({b for _, b in counts})

    # --- Console table ---
    print("\nContingency table (rows = planted type, cols = recovered block):")
    header = f"  {'type':<8}" + "".join(f"  blk_{b}" for b in recovered_blocks)
    print(header)
    for t in planted_types:
        row = f"  type_{t:<4}" + "".join(
            f"  {counts.get((t, b), 0):>5}" for b in recovered_blocks
        )
        print(row)
    print("  (diagonal dominance = good recovery of planted structure)")

    # --- Heatmap ---
    mat_raw  = np.array(
        [[counts.get((t, b), 0) for b in recovered_blocks] for t in planted_types],
        dtype=float,
    )
    mat_norm = mat_raw / mat_raw.sum(axis=1, keepdims=True).clip(min=1)

    n_cols = len(recovered_blocks)
    n_rows = len(planted_types)
    fig, ax = plt.subplots(figsize=(max(4, n_cols * 1.4 + 1), max(3, n_rows * 1.1 + 1)))
    im = ax.imshow(mat_norm, cmap="Blues", vmin=0, vmax=1, aspect="auto")

    for i in range(n_rows):
        for j in range(n_cols):
            txt_color = "white" if mat_norm[i, j] > 0.55 else "black"
            ax.text(
                j, i, str(int(mat_raw[i, j])),
                ha="center", va="center", fontsize=11,
                fontweight="bold", color=txt_color,
            )

    ax.set_xticks(range(n_cols))
    ax.set_xticklabels([f"block {b}" for b in recovered_blocks], rotation=45, ha="right")
    ax.set_yticks(range(n_rows))
    ax.set_yticklabels([f"type {t}" for t in planted_types])
    ax.set_xlabel("Recovered SBM block")
    ax.set_ylabel("Planted type (ground truth)")
    ax.set_title(
        "Block recovery: planted type vs. recovered SBM block\n"
        "Colour = fraction of planted-type virksomhets in block  ·  number = virksomhet count"
    )
    plt.colorbar(im, ax=ax, label="Fraction of planted type assigned to block")
    plt.tight_layout()

    heatmap_path = output_dir / "contingency_heatmap.pdf"
    fig.savefig(heatmap_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Contingency heatmap written to {heatmap_path}")


# ==== STEP 6: BLOCK FLOW DENSITY =============================================

def plot_block_density(blocks: dict[str, int],
                       flows_cache: Path,
                       output_dir: Path) -> None:
    """Save block_flow_density.pdf: fraction of total worker transitions
    flowing between each pair of blocks.

    blocks      — {virksomhet_id: recovered_block} from sbm_node_blocks.csv
    flows_cache — parquet with virksomhet_from, virksomhet_to, weight columns
    """
    flows = pq.read_table(flows_cache).to_pydict()

    raw_blocks = sorted(set(blocks.values()))
    blk_to_idx = {b: i for i, b in enumerate(raw_blocks)}
    n_blk      = len(raw_blocks)

    mat = np.zeros((n_blk, n_blk), dtype=float)
    for from_, to_, w in zip(flows["virksomhet_from"],
                              flows["virksomhet_to"],
                              flows["weight"]):
        bi = blk_to_idx.get(blocks.get(from_))
        bj = blk_to_idx.get(blocks.get(to_))
        if bi is not None and bj is not None:
            mat[bi, bj] += int(w)

    total = mat.sum()
    mat_frac = mat / total if total > 0 else mat

    fig, ax = plt.subplots(figsize=(max(4, n_blk * 1.4 + 1), max(3, n_blk * 1.1 + 1)))
    im = ax.imshow(mat_frac, cmap="YlOrRd", aspect="auto", vmin=0)

    for i in range(n_blk):
        for j in range(n_blk):
            val       = mat_frac[i, j]
            threshold = mat_frac.max() * 0.6
            txt_color = "white" if val > threshold else "black"
            ax.text(
                j, i, f"{val:.2f}",
                ha="center", va="center", fontsize=10,
                fontweight="bold", color=txt_color,
            )

    labels = [f"block {raw_blocks[i]}" for i in range(n_blk)]
    ax.set_xticks(range(n_blk))
    ax.set_xticklabels(labels, rotation=45, ha="right")
    ax.set_yticks(range(n_blk))
    ax.set_yticklabels(labels)
    ax.set_xlabel("Destination block")
    ax.set_ylabel("Origin block")
    ax.set_title(
        "Inter-block worker flow distribution\n"
        f"Fraction of total transitions (N={int(total):,})"
    )
    plt.colorbar(im, ax=ax, label="Fraction of all worker transitions")
    plt.tight_layout()

    density_path = output_dir / "block_flow_density.pdf"
    fig.savefig(density_path, bbox_inches="tight")
    plt.close(fig)
    print(f"Block flow density plot written to {density_path}")


# ==== MAIN ===================================================================

def main():
    if not BLOCKS_CSV.exists():
        print(
            f"ERROR: {BLOCKS_CSV} not found.\n"
            "Run sbm_firms.py first:\n"
            "  python sbm_firms.py",
            file=sys.stderr,
        )
        sys.exit(1)

    blocks = _load_blocks(BLOCKS_CSV)
    print(f"Loaded {len(blocks)} block assignments from {BLOCKS_CSV}")

    virk_types = _load_virk_types(VIRK_TYPES_PATH)
    if virk_types:
        print(f"Loaded {len(virk_types)} planted types from {VIRK_TYPES_PATH}")
        compare_blocks(blocks, virk_types, OUTPUT_DIR)
    else:
        print(f"(virk_types.csv not found at {VIRK_TYPES_PATH}; skipping contingency table.)")

    plot_block_density(blocks, FLOWS_CACHE, OUTPUT_DIR)


if __name__ == "__main__":
    main()
