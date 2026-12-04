#!/usr/bin/env bash

PATH2SCRIPT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

set -u
source "$PATH2SCRIPT/../tests_aux.sh"

TMP_WORK=$(mktemp -d)
trap 'rm -rf "$TMP_WORK"' EXIT
cd "$TMP_WORK" || exit 1

echo "*** taxonkit_children & taxonkit upgrade tests"

set +xe
must_fail "taxonkit_children.sh"
must_fail "taxonkit_children.sh ifile2"
must_fail "taxonkit_children.sh ifile2 ofile "
must_fail "taxonkit_children.sh ifile2 ofile nodb"

cat <<EOF > ifile
1136698
1524213
1524214
EOF

# 1. taxonkit_children.sh with default DB (catches piped-stdin & list flag regressions in TaxonKit upgrades)
must_succeed "taxonkit_children.sh ifile ofile"
must_succeed '[ $(wc -l < ofile) -gt 10 ]'
# Every line must be a valid integer taxid (no blank lines, no indentation, no log/header leakage)
must_succeed '[ $(grep -cvE "^[0-9]+$" ofile) -eq 0 ]'
# Input parent taxids must be included in output
must_succeed 'grep -qx "1136698" ofile'
must_succeed 'grep -qx "1524213" ofile'
must_succeed 'grep -qx "1524214" ofile'

# 2. taxonkit_children.sh with explicit DB directory
TAXDB_DIR="$(dirname "$(command -v taxonkit_children.sh)")/../db"
must_succeed "taxonkit_children.sh ifile ofile_explicit '$TAXDB_DIR'"
must_succeed 'diff -q ofile ofile_explicit'

# 3. TaxonKit lineage/reformat2 compatibility (catches NCBI March 2025 superkingdom -> domain/acellular root changes)
printf "55837\n562\n10239\n999999999\n" > reformat_in.txt
if taxonkit reformat2 -h >/dev/null 2>&1; then
    must_succeed "taxonkit reformat2 --data-dir '$TAXDB_DIR' -I 1 -f '{domain|acellular root|superkingdom};{phylum};{class};{order};{family};{genus};{species}' reformat_in.txt > reformat_out.tsv"
else
    must_succeed "cat reformat_in.txt | taxonkit lineage --data-dir '$TAXDB_DIR' | taxonkit reformat --data-dir '$TAXDB_DIR' | cut -f 1,3 > reformat_out.tsv"
fi
# Eukaryota (55837), Bacteria (562), Viruses (10239) must all resolve non-empty K (domain/superkingdom)
must_succeed 'grep -qE "^55837[[:space:]]+Eukaryota;Mollusca;Bivalvia;Unionida;Unionidae;Unio;Unio pictorum$" reformat_out.tsv'
must_succeed 'grep -qE "^562[[:space:]]+Bacteria;[^;]+;[^;]+;[^;]+;Enterobacteriaceae;Escherichia;Escherichia coli$" reformat_out.tsv'
must_succeed 'grep -qE "^10239[[:space:]]+Viruses;;;;;;$" reformat_out.tsv'
# Every valid taxid row must have exactly 6 semicolons (7 canonical ranks)
must_succeed 'awk -F"\t" "\$1 != 999999999 { if (gsub(/;/, \"&\", \$2) != 6) exit 1 }" reformat_out.tsv'

echo "Failed tests: $num_failed"
echo "Number of tests: $num_tests"
exit "$num_failed"
