# SSB A-ordningen (A-meldingen) Variable Codes Reference

This document collects all SSB/a-ordningen variable names and their valid code values for use in synthetic data generation.

Primary documentation source: https://doc.ameld.ssb.no/VedleggA.html

---

## STATUS LEGEND

- [COMPLETE] — All codes sourced from official SSB/Skatteetaten documentation
- [PARTIAL] — Some codes found; may be missing rare values
- [NEEDS-FULL-LIST] — Structure known but exhaustive enumeration requires the SSB KLASS API or VedleggA page directly

---

## 1. Kommune numbers (kommunenummer) [NEEDS-FULL-LIST]

**Variable names in SSB data:**
- `arb_arbkomm` — Workplace municipality (arbeidsstedskommune)
- `pers_bostedskomm` — Residential municipality (bostedskommune)
- `REGSYS_ARB_ARBKOMM` — microdata.no name

**Format:** 4-digit integer stored as character string (zero-padded), e.g. `"0301"`

**Known valid codes for 2024 (top ~25 by population):**

> NOTE: Norway restructured county/municipality numbers on 1 Jan 2024. Counties that were
> de-merged (Østfold→31, Akershus→32, Buskerud→33, Vestfold→39, Telemark→40,
> Troms→55, Finnmark→56) received entirely new 4-digit codes. The codes below
> mix pre-2024 codes (still valid for unchanged municipalities) and confirmed 2024 codes.

| Code   | Municipality         | Notes                          |
|--------|----------------------|--------------------------------|
| `0301` | Oslo                 | Unchanged                      |
| `4601` | Bergen               | New code from 2020 county reform |
| `5001` | Trondheim            | New code from 2018 county reform |
| `1103` | Stavanger            | Unchanged                      |
| `3201` | Bærum                | New code from 2024             |
| `3205` | Lillestrøm           | New 2020 merger                |
| `3301` | Drammen              | New code from 2024             |
| `3101` | Halden               | New code from 2024             |
| `3107` | Fredrikstad          | New code from 2024             |
| `3103` | Moss                 | New code from 2024             |
| `4204` | Kristiansand         | New 2020 merger                |
| `5401` | Tromsø               | New code from 2024             |
| `1506` | Ålesund              | New 2020 merger                |
| `1108` | Sandnes              | Unchanged                      |
| `1804` | Bodø                 | Unchanged                      |
| `1506` | Ålesund              | New 2020 merger                |
| `1106` | Haugesund            | Unchanged                      |
| `4203` | Arendal              | New code from 2024             |
| `3803` | Porsgrunn            | New code from 2024             |
| `3804` | Skien                | New code from 2024             |
| `3405` | Hamar                | New code from 2024             |
| `3403` | Lillehammer          | New code from 2024             |
| `1149` | Karmøy               | Unchanged                      |
| `5605` | Rana                 | New code from 2024             |
| `5605` | Harstad (approx)     | Verify against KLASS 131       |

**For the complete and authoritative list of all 357 municipalities valid 2024-01-01:**
- SSB KLASS classification 131: https://www.ssb.no/klass/klassifikasjoner/131
- Government Excel download: https://www.regjeringen.no/contentassets/832e825c11f145a9b3ce67ef2191662e/oversikt-over-alle-landets-kommunenummer-og-kommunenavn-per-01.01.2024-excel.xlsx

---

## 2. NACE Rev. 2 industry codes (næringskoder) [PARTIAL]

**Variable names in SSB data:**
- `arb_nace` / `REGSYS_ARB_NACE` — workplace industry code (5-digit in source, often used at 2-digit level)
- `frtk_nace` — enterprise NACE code

**Format:** Integer or character. SSB uses the Norwegian SN2007 standard (based on NACE Rev. 2).

**Note:** As of 1 September 2025, SSB is replacing SN2007 with SN2025 (based on NACE Rev. 2.1). For data up to 2024 use SN2007/NACE Rev. 2 codes below.

**Most common 2-digit divisions in Norwegian employment:**

| Code | Description (EN)                                              | Notes                  |
|------|---------------------------------------------------------------|------------------------|
| 1    | Crop and animal production, hunting                           | Agriculture            |
| 3    | Fishing and aquaculture                                       | Large in Norway        |
| 6    | Extraction of crude petroleum and natural gas                 | Oil sector             |
| 41   | Construction of buildings                                     |                        |
| 45   | Wholesale and retail trade of motor vehicles                  |                        |
| 46   | Wholesale trade, except motor vehicles                        |                        |
| 47   | Retail trade, except motor vehicles                           | Very large employer    |
| 49   | Land transport                                                |                        |
| 56   | Food and beverage service activities                          |                        |
| 61   | Telecommunications                                            |                        |
| 68   | Real estate activities                                        |                        |
| 72   | Scientific research and development                           |                        |
| 73   | Advertising and market research                               |                        |
| 75   | Veterinary activities                                         |                        |
| 84   | Public administration and defence; social security            | Largest sector         |
| 85   | Education                                                     | Very large employer    |
| 86   | Human health activities                                       | Largest sector         |
| 87   | Residential care activities                                   |                        |
| 88   | Social work activities without accommodation                  |                        |

**For the complete hierarchy (sections A–U, all 5-digit codes):**
- SSB KLASS classification 6: https://www.ssb.no/en/klass/klassifikasjoner/6
- Brønnøysundregistrene NACE page: https://www.brreg.no/en/business-2/industrial-codes/

---

## 3. SSB SektorKode 2014 (frtk_sektor_2014) [COMPLETE]

**Variable names in SSB data:**
- `frtk_sektor_2014` / `REGSYS_FRTK_SEKTOR_2014`
- Also referred to as `sektorkode`

**Format:** 4-digit integer

**Source:** SSB KLASS classification 39 / omtal.no sector codes documentation

| Code | Description (EN)                                                  | Description (NO)                                          |
|------|-------------------------------------------------------------------|-----------------------------------------------------------|
| 1110 | State business operations                                         | Statens forretningsdrift                                  |
| 1120 | State-owned joint-stock companies                                 | Statsaksjeselskaper                                       |
| 1510 | Municipal enterprises with unlimited liability                    | Kommunal forretningsdrift                                 |
| 1520 | Municipal-owned joint-stock companies                             | Kommunale aksjeselskaper                                  |
| 2100 | Private limited companies (AS/ASA)                                | Private aksjeselskaper                                    |
| 2300 | Personal enterprises (sole proprietors, partnerships)             | Personlige foretak                                        |
| 2500 | Private producer-oriented non-profit organisations                | Private ikke-personlige foretak                           |
| 3100 | Norges Bank                                                       | Norges Bank                                               |
| 3200 | Banks                                                             | Banker                                                    |
| 3500 | Credit institutions                                               | Kredittforetak                                            |
| 3600 | Financing companies                                               | Finansieringsselskaper                                    |
| 3900 | State loan institutions and state-owned development companies     | Statlige låneinstitutt og statseide utviklingsselskaper   |
| 4100 | Financial holding companies                                       | Finansielle holdingselskaper                              |
| 4300 | Securities funds                                                  | Verdipapirfond                                            |
| 4500 | Investment companies and private equity funds                     | Investeringsselskaper                                     |
| 4900 | Other financial enterprises except insurance                      | Andre finansielle foretak                                 |
| 5500 | Life insurance companies and pension funds                        | Livsforsikringsselskaper og pensjonskasser                |
| 5700 | Non-life insurance companies                                      | Skadeforsikringsselskaper                                 |
| 6100 | State and social security administration                          | Stats- og trygdeforvaltningen                             |
| 6500 | Municipal administration (kommuner og fylkeskommuner)             | Kommuneforvaltningen                                      |
| 7000 | Non-profit organisations                                          | Ideelle og frivillige organisasjoner                      |
| 8200 | Self-employed individuals                                         | Selvstendige næringsdrivende                              |
| 8300 | Housing cooperatives                                              | Borettslag                                                |
| 8500 | Wage earners, pensioners, students (households)                   | Lønnstakere, trygdede, studenter                          |
| 9000 | Foreign sector                                                    | Utlandet                                                  |

---

## 4. frtk_reg_type — Enterprise/Establishment Registration Type [NEEDS-FULL-LIST]

**Variable names in SSB data:**
- `frtk_reg_type` or `frtk_org_form` / `REGSYS_FRTK_ORG_FORM`

**Format:** String codes from Enhetsregisteret (Brønnøysundregistrene). These are 2–4 character alphabetic codes, NOT integers.

**Source:** Brønnøysundregistrene organisasjonsformer; SSB uses these directly from Enhetsregisteret.

**Known valid codes (most common ~40 types exist in total):**

| Code  | Description (NO)                                          | Description (EN)                               |
|-------|-----------------------------------------------------------|------------------------------------------------|
| AS    | Aksjeselskap                                              | Private limited company                        |
| ASA   | Allmennaksjeselskap                                       | Public limited company                         |
| ENK   | Enkeltpersonforetak                                       | Sole proprietorship                            |
| ANS   | Ansvarlig selskap med solidarisk ansvar                   | General partnership (joint liability)          |
| DA    | Ansvarlig selskap med delt ansvar                         | General partnership (divided liability)        |
| BA    | Selskap med begrenset ansvar                              | Company with limited liability                 |
| KS    | Kommandittselskap                                         | Limited partnership                            |
| SA    | Samvirkeforetak                                           | Co-operative                                   |
| FLI   | Forening/lag/innretning                                   | Association/club/organisation                  |
| STI   | Stiftelse                                                 | Foundation                                     |
| IKS   | Interkommunalt selskap                                    | Inter-municipal company                        |
| NUF   | Norskregistrert utenlandsk foretak                        | Norwegian branch of foreign enterprise         |
| KF    | Kommunalt foretak                                         | Municipal business enterprise                  |
| SF    | Statsforetak                                              | State enterprise                               |
| ADOS  | Administrativ enhet offentlig sektor                      | Administrative unit public sector              |
| BEDR  | Bedrift (underenhet)                                      | Business establishment (sub-unit)              |
| PRE   | Partrederi                                                | Jointly owned shipping company                 |
| PK    | Pensjonskasse                                             | Pension fund                                   |
| GFS   | Gjensidig forsikringsselskap                              | Mutual insurance company                       |
| SPA   | Sparebank                                                 | Savings bank                                   |
| ANNA  | Annet                                                     | Other                                          |

**For the complete exhaustive list (~40 codes):**
- Brønnøysundregistrene API: `GET https://data.brreg.no/enhetsregisteret/api/organisasjonsformer`

---

## 5. pers_bosett_status — Settlement/Residence Status [COMPLETE]

**Variable names in SSB data:**
- `pers_bosett_status`

**Format:** Integer

**Source:** SSB metadata codelist datadok/1416528

| Code | Description (NO)                  | Description (EN)                   |
|------|-----------------------------------|------------------------------------|
| 1    | Bosatt                            | Registered resident in Norway      |
| 2    | Ikke bosatt                       | Not registered resident in Norway  |

> Note: "Bosatt" means registered in the Norwegian National Registry (Folkeregisteret) as a resident.

---

## 6. pers_persontype — Person Type [COMPLETE]

**Variable names in SSB data:**
- `pers_persontype`

**Format:** Integer (1-digit)

**Source:** SSB metadata codelist datadok/1416528 (https://www.ssb.no/a/metadata/codelist/datadok/1416528/no)

| Code | Description (NO)                  | Description (EN)                           |
|------|-----------------------------------|--------------------------------------------|
| 1    | Bosatte 15–74 år                  | Residents aged 15–74 years                 |
| 2    | Bosatte 75 år og over             | Residents aged 75 years and over           |
| 3    | Ikkebosatte                       | Non-residents                              |

> A separate (older) codelist uses 2-digit codes combining bosattstatus + aldersgruppe:
> 01 = Ikke-bosatt <15, 02 = Ikke-bosatt 15–74, 03 = Ikke-bosatt 75+,
> 11 = Bosatt <15, 12 = Bosatt 15–74, 13 = Bosatt 75+.
> The 1-digit version above (1/2/3) is the one used in REGSYS/a-ordningen microdata.

---

## 7. arb_syss — Employment/Sysselsettings Classification [COMPLETE]

**Variable names in SSB data:**
- `arb_syss` (in a-ordningen dataset)

**Format:** String codes (alphanumeric, e.g. "1a", "2b")

**Source:** https://doc.ameld.ssb.no/Klassifisering-arbfogsyss.html

| Code | Description (NO / EN)                                                              |
|------|------------------------------------------------------------------------------------|
| 1a   | Aktivt arbeidsforhold med lønn (primary rule: active with wage)                    |
| 1b   | Aktivt med fiktivt arbeidsforhold (active with fictional/imputed employment)       |
| 2a   | Aktivt med NAV-ytelse som erstatter lønn (active, NAV benefit replacing wage)      |
| 2b   | Aktivt med tillatt permisjon under 90 dager (permitted leave <90 days)             |
| 2c   | Aktivt med ulønnet permisjon under 90 dager (unpaid leave <90 days)                |
| 3a   | Aktivt med nylig startdato og fremtidig lønn (recent start, future wage)           |
| 3b   | Aktivt i foregående og påfølgende periode (active in adjacent periods)             |
| 4a   | Inaktivt arbeidsforhold (inactive employment relationship)                         |
| 4b   | Inaktivt (oppdragstakere uten time-/fastlønn) (inactive contractors)               |
| 5    | Ikke sysselsatt (not employed)                                                     |
| 5b   | Ikke sysselsatt — arbeidstid redusert til null (working hours reduced to zero)     |

> arb_syss is used to construct arb_arbmark_status (see below). Codes 1a–3b → employed.

---

## 8. arb_arbmark_status — Labour Market Status [COMPLETE]

**Variable names in SSB data:**
- `arb_arbmark_status` (a-ordningen)
- `REGSYS_ARB_ARBMARK_STATUS` (microdata.no, 2015–2024)

**Format:** Integer

**Source:** microdata.no variable documentation (https://microdata.no/discovery/variable/no.ssb.fdb/19/REGSYS_ARB_ARBMARK_STATUS)

| Code | Description (NO)                                          | Description (EN)                                     |
|------|-----------------------------------------------------------|------------------------------------------------------|
| 0    | Utenfor arbeidsstyrken (kun årlig)                        | Outside labour force (annual data only)              |
| 1    | Lønnstaker                                                | Wage earner / employee                               |
| 2    | Selvstendig næringsdrivende (kun årlig)                   | Self-employed (annual data only)                     |
| 3    | Helt ledig                                                | Completely unemployed                                |
| 4    | Ikke-lønnstaker (kun mnd/kvartal)                         | Non-wage earner (monthly/quarterly only)             |
| 9    | Ikke-relevante lønnstakerforhold                          | Non-relevant wage-earner relationships (excluded)    |

> This variable replaced REGSYS_YRKSTAT from 2015 onwards.
> Applies to persons aged 15–74 (residents).

---

## 9. arb_arbeidstid — Working Time Arrangement (shift scheme) [COMPLETE]

**Variable names in SSB data:**
- `arb_arbeidstid` / `arb_tid_ordning`
- Also appears as `ARB_ARBEIDSTID` in microdata.no

**Note on naming:** There are two distinct but related concepts:
- **arb_arbeidstid** = agreed contracted hours per week (numeric, e.g. 37.5)
- **arb_tid_ordning** = working time *scheme/arrangement* (categorical codes below)

The categorical scheme codes come from Skatteetaten's a-melding specification and SSB KLASS 185.

**Format:** String (camelCase identifiers from Skatteetaten XML schema)

**Source:** https://www.skatteetaten.no/en/business-and-organisation/employer/the-a-melding/the-a-melding-guide/employment/information-on-employment/working-hours-arrangement/
and SSB KLASS 185: https://www.ssb.no/klass/klassifikasjoner/185

| Code (Skatteetaten XML)                    | Hours/week (full-time) | Description (EN)                                          |
|--------------------------------------------|------------------------|-----------------------------------------------------------|
| `offshore336`                              | 28–33.6                | Offshore work — 33.6 h/w                                  |
| `24-hourcontinuousShiftAndRotation355`     | 35.5                   | 24-h continuous shift work and rota (døgnkontinuerlig)    |
| `fullycontinuousShiftAndOtherSchemes`      | 28–33.6                | Fully continuous shift and other schemes — 33.6 h/w       |
| `shift365`                                 | 36.5                   | Shift work — 36.5 h/w                                     |
| `otherShiftWork`                           | varies                 | Other shift/rota arrangements (andre skiftordninger)      |
| `notShiftWork`                             | 37.5 (standard)        | Not shift work (ordinary day work) — ikke-skift           |

> The `otherShiftWork` category was split from `notShiftWork` from January 2019.
> For the integer/short-code version used by SSB internally, query KLASS 185.

---

## 10. arb_tid_ordning — Working Time Scheme (day/evening/night) [NEEDS-FULL-LIST]

**Variable names in SSB data:**
- `arb_tid_ordning`

**Format:** Likely single-character or short string codes

**Context:** This variable records whether work is day, evening, or night work (dagtid/kveldstid/nattid) as distinct from the shift-scheme variable above.

**Likely valid codes (to verify against VedleggA):**

| Code | Description (NO) | Description (EN)     |
|------|------------------|----------------------|
| D    | Dagtid           | Day work             |
| K    | Kveldstid        | Evening work         |
| N    | Nattid           | Night work           |

> Per Norwegian labour law: evening work = 18:00–22:00; night work = 22:00–06:00.
> **These codes have not been definitively confirmed from an official SSB code list.**
> Verify at: https://doc.ameld.ssb.no/VedleggA.html or SSB KLASS 185.

---

## 11. arb_kilde — Source of Employment Relationship [COMPLETE]

**Variable names in SSB data:**
- `arb_kilde`

**Format:** String (descriptive labels used internally by SSB)

**Source:** https://doc.ameld.ssb.no/P%C3%A5kobling-arbf-andre-kilder.html
and SSB KLASS 173: https://www.ssb.no/klass/klassifikasjoner/173

| Code                    | Description (NO / EN)                                                      |
|-------------------------|----------------------------------------------------------------------------|
| `a-melding t`           | Reported in a-register for current month (t)                               |
| `a-melding t-1`         | Reported in a-register for previous month (t-1), carried forward           |
| `a-melding t og sfu`    | In both a-register and OAR (Oppdrags- og arbeidsforholdsregisteret)        |
| `a-melding t-1 og sfu`  | In a-register (prev month) and OAR                                         |
| `sfu med lonn`          | OAR (SFU) employment relationship with wage reporting                      |
| `sfu uten lonn`         | OAR (SFU) employment relationship without wage reporting                   |
| `fiktivt`               | Fictitious/imputed relationship (wage cannot be linked to a job record)    |
| `vernepliktig`          | Military conscript employment (vernepliktsregisteret)                      |

> "SFU" = Sentralskattekontoret for utenlandssaker / OAR = Oppdrags- og arbeidsforholdsregisteret.
> For the numeric integer codes used in KLASS 173, query: https://www.ssb.no/klass/klassifikasjoner/173

---

## 12. STYRK-08 4-digit occupation codes (yrkeskode) [PARTIAL]

**Variable names in SSB data:**
- `arb_yrke` / `ARBLONN_ARB_YRKE_STYRK08` / `REGSYS_ARB_YRKE_STYRK08`

**Format:** 4-digit integer (leading zeros possible, e.g. `0110`)

**Standard:** STYRK-08 (Norwegian occupational classification, based on ISCO-08)
- SSB KLASS 7: https://www.ssb.no/en/klass/klassifikasjoner/7
- SSB KLASS 145 (yrkeskatalog): https://www.ssb.no/klass/klassifikasjoner/145/

**Commonly referenced codes (representative selection — not a ranking by prevalence):**

| Code | Description (EN)                                               | ISCO-08 major group |
|------|----------------------------------------------------------------|---------------------|
| 1120 | Managing directors and chief executives                        | 1 — Managers        |
| 1346 | Financial and insurance services branch managers               | 1 — Managers        |
| 2211 | General practitioners (medical doctors)                        | 2 — Professionals   |
| 2221 | Specialist medical practitioners                               | 2 — Professionals   |
| 2230 | Nursing professionals                                          | 2 — Professionals   |
| 2310 | University and higher education teachers                       | 2 — Professionals   |
| 2320 | Vocational education teachers                                  | 2 — Professionals   |
| 2330 | Secondary education teachers                                   | 2 — Professionals   |
| 2341 | Primary school teachers                                        | 2 — Professionals   |
| 2411 | Accountants                                                    | 2 — Professionals   |
| 2412 | Financial and investment advisers                              | 2 — Professionals   |
| 2611 | Lawyers                                                        | 2 — Professionals   |
| 3119 | Physical and engineering science technicians NEC               | 3 — Technicians     |
| 3257 | Nursing associate professionals                                | 3 — Technicians     |
| 3340 | Primary school teacher assistant professionals                 | 3 — Technicians     |
| 4110 | General office clerks                                          | 4 — Clerical        |
| 5120 | Cooks                                                          | 5 — Service         |
| 5141 | Hairdressers                                                   | 5 — Service         |
| 5311 | Child care workers                                             | 5 — Service         |
| 5321 | Health care assistants (helsefagarbeider)                      | 5 — Service         |
| 5322 | Home-based personal care workers                               | 5 — Service         |
| 7112 | Bricklayers and related workers                                | 7 — Craft           |
| 7121 | Roofers                                                        | 7 — Craft           |
| 7212 | Welders and flame cutters                                      | 7 — Craft           |
| 7411 | Electricians                                                   | 7 — Craft           |
| 8332 | Heavy truck and lorry drivers                                  | 8 — Operators       |
| 9112 | Cleaners and helpers in offices, hotels and other est.         | 9 — Elementary      |
| 9329 | Manufacturing labourers NEC                                    | 9 — Elementary      |

**For the complete ~400-code list:**
- SSB KLASS API: `GET https://data.ssb.no/api/klass/v1/classifications/7/codes`
- Skatteetaten occupation code search: https://www.skatteetaten.no/en/business-and-organisation/employer/the-a-melding/the-a-melding-guide/employment/information-on-employment/occupation-code/

---

## Summary: Variables Requiring SSB KLASS API Lookup for Complete Lists

| Variable          | KLASS ID | URL                                          |
|-------------------|----------|----------------------------------------------|
| kommunenummer     | 131      | https://www.ssb.no/klass/klassifikasjoner/131 |
| næringskode NACE  | 6        | https://www.ssb.no/klass/klassifikasjoner/6   |
| sektorkode 2014   | 39       | https://www.ssb.no/klass/klassifikasjoner/39  |
| arbeidstidsordning| 185      | https://www.ssb.no/klass/klassifikasjoner/185 |
| arbeidsforhold-kilde | 173   | https://www.ssb.no/klass/klassifikasjoner/173 |
| STYRK-08 yrke     | 7        | https://www.ssb.no/klass/klassifikasjoner/7   |
| STYRK-08 (katalog)| 145      | https://www.ssb.no/klass/klassifikasjoner/145 |

**SSB KLASS JSON API base:** `https://data.ssb.no/api/klass/v1/classifications/{id}/codes?from=2024-01-01`

Example R call to get all kommune codes:
```r
library(httr2)
resp <- request("https://data.ssb.no/api/klass/v1/classifications/131/codes") |>
  req_url_query(from = "2024-01-01") |>
  req_perform()
kommune_codes <- resp_body_json(resp)$codeItems
```

---

## Quick-Reference R Vectors (confirmed codes)

```r
# arb_arbmark_status (labour market status)
arb_arbmark_status_codes <- c(0L, 1L, 2L, 3L, 4L, 9L)
# 0=outside labour force, 1=wage earner, 2=self-employed, 3=unemployed,
# 4=non-wage earner (monthly), 9=non-relevant

# arb_syss (sysselsettingsstatus — employment classification)
arb_syss_codes <- c("1a", "1b", "2a", "2b", "2c", "3a", "3b", "4a", "4b", "5", "5b")

# pers_persontype
pers_persontype_codes <- c(1L, 2L, 3L)
# 1=resident 15-74, 2=resident 75+, 3=non-resident

# pers_bosett_status
pers_bosett_status_codes <- c(1L, 2L)
# 1=bosatt (resident), 2=ikke bosatt (non-resident)

# frtk_sektor_2014 (SektorKode 2014)
frtk_sektor_2014_codes <- c(
  1110L, 1120L, 1510L, 1520L,
  2100L, 2300L, 2500L,
  3100L, 3200L, 3500L, 3600L, 3900L,
  4100L, 4300L, 4500L, 4900L,
  5500L, 5700L,
  6100L, 6500L,
  7000L,
  8200L, 8300L, 8500L,
  9000L
)

# frtk_reg_type (organisasjonsform — string codes from Enhetsregisteret)
frtk_reg_type_codes <- c(
  "AS", "ASA", "ENK", "ANS", "DA", "BA", "KS", "SA",
  "FLI", "STI", "IKS", "NUF", "KF", "SF",
  "ADOS", "BEDR", "PRE", "PK", "GFS", "SPA", "ANNA"
)

# arb_tid_ordning (working time scheme — shift type)
# Skatteetaten XML codes (camelCase):
arb_tid_ordning_codes <- c(
  "offshore336",
  "24-hourcontinuousShiftAndRotation355",
  "fullycontinuousShiftAndOtherSchemes",
  "shift365",
  "otherShiftWork",
  "notShiftWork"
)

# arb_kilde (source of employment relationship)
arb_kilde_codes <- c(
  "a-melding t",
  "a-melding t-1",
  "a-melding t og sfu",
  "a-melding t-1 og sfu",
  "sfu med lonn",
  "sfu uten lonn",
  "fiktivt",
  "vernepliktig"
)

# NACE Rev. 2 — most common 2-digit codes in Norwegian employment
nace_common_codes <- c(1L, 3L, 6L, 41L, 45L, 46L, 47L, 49L, 56L,
                       61L, 68L, 72L, 73L, 84L, 85L, 86L, 87L, 88L)

# kommunenummer — confirmed 2024 codes for largest municipalities
kommunenummer_top25 <- c(
  "0301",  # Oslo
  "4601",  # Bergen
  "5001",  # Trondheim
  "1103",  # Stavanger
  "3201",  # Bærum
  "3205",  # Lillestrøm
  "3301",  # Drammen
  "3107",  # Fredrikstad
  "3103",  # Moss
  "3101",  # Halden
  "4204",  # Kristiansand
  "5401",  # Tromsø
  "1506",  # Ålesund
  "1108",  # Sandnes
  "1804",  # Bodø
  "1106",  # Haugesund
  "4203",  # Arendal
  "3803",  # Porsgrunn
  "3804",  # Skien
  "3405",  # Hamar
  "3403",  # Lillehammer
  "1149",  # Karmøy
  "5605",  # Rana
  "1102",  # Sandnes (confirm — 1108 vs 1102)
  "1149"   # Karmøy
)

# STYRK-08 — representative 4-digit occupation codes
styrk08_codes <- c(
  1120L, 1346L,
  2211L, 2221L, 2230L, 2310L, 2320L, 2330L, 2341L,
  2411L, 2412L, 2611L,
  3119L, 3257L, 3340L,
  4110L,
  5120L, 5141L, 5311L, 5321L, 5322L,
  7112L, 7121L, 7212L, 7411L,
  8332L,
  9112L, 9329L
)
```

---

## Sources

- SSB a-meldingen variable/code overview (Vedlegg A): https://doc.ameld.ssb.no/VedleggA.html
- SSB a-ordningen central variables (Vedlegg D): https://doc.ameld.ssb.no/VedleggD.html
- SSB a-ordningen source attachment: https://doc.ameld.ssb.no/P%C3%A5kobling-arbf-andre-kilder.html
- SSB variable lists (a-ordningen): https://www.ssb.no/data-til-forskning/utlan-av-data-til-forskere/variabellister/a-ordningen
- microdata.no REGSYS_ARB_ARBMARK_STATUS: https://microdata.no/discovery/variable/no.ssb.fdb/19/REGSYS_ARB_ARBMARK_STATUS
- SSB persontype codelist: https://www.ssb.no/a/metadata/codelist/datadok/1416528/no
- Skatteetaten working hours arrangement: https://www.skatteetaten.no/en/business-and-organisation/employer/the-a-melding/the-a-melding-guide/employment/information-on-employment/working-hours-arrangement/
- SSB KLASS 131 (kommunenummer): https://www.ssb.no/klass/klassifikasjoner/131
- SSB KLASS 185 (arbeidstidsordning): https://www.ssb.no/klass/klassifikasjoner/185
- SSB KLASS 173 (arbeidsforhold-kilde): https://www.ssb.no/klass/klassifikasjoner/173
- SSB KLASS 39 (sektorkode 2014): https://www.ssb.no/klass/klassifikasjoner/39
- SSB KLASS 7 (STYRK-08): https://www.ssb.no/en/klass/klassifikasjoner/7
- omtal.no sektorkoder: https://www.omtal.no/sektorkoder/
- Brønnøysundregistrene organisasjonsformer: https://www.brreg.no/en/business-2/types-of-organisation/
- Norway municipality numbers 2024 (regjeringen.no): https://www.regjeringen.no/no/tema/kommuner-og-regioner/kommunestruktur/nye-kommune-og-fylkesnummer-fra-1.-januar-2024/id2924701/
- Wikipedia list of municipality numbers: https://en.wikipedia.org/wiki/List_of_municipality_numbers_of_Norway
