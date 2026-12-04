#!/usr/bin/env bash

PATH2SCRIPT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TEST_FILES="$PATH2SCRIPT/test_files"

set -u
source "$PATH2SCRIPT/tests_aux.sh"

TMP_WORK=$(mktemp -d)
trap 'rm -rf "$TMP_WORK"' EXIT
cd "$TMP_WORK" || exit 1

echo "*** metabinkit_blast* tests"

set +xe

# Version check regression test (catches blastn -version format changes across BLAST+ upgrades)
must_succeed "metabinkit_blast -v"
must_succeed "metabinkit_blastgendb -v"

must_fail "metabinkit_blast &> /dev/null"
must_fail "metabinkit_blastgendb &> /dev/null"

must_fail "metabinkit_blast -i &> /dev/null"
must_fail "metabinkit_blastgendb -i &> /dev/null"

must_fail "metabinkit_blast -f &> /dev/null"
must_fail "metabinkit_blastgendb -f &> /dev/null"

must_fail "metabinkit_blast -f _file_does_not_exist &> /dev/null"
must_fail "metabinkit_blastgendb -f _file_does_not_exist &> /dev/null"

must_fail "metabinkit_blast -f '$TEST_FILES/test_db.fasta' &> /dev/null"

must_fail "metabinkit_blastgendb -f '$TEST_FILES/test_db.fasta' &> /dev/null"

must_fail "metabinkit_blastgendb -f '$TEST_FILES/test_db.fasta' -o &> /dev/null"

must_succeed "metabinkit_blastgendb -f '$TEST_FILES/test_db.fasta' -o db/test"
## db/test.taxid_map.tsv generated before
must_succeed "metabinkit_blastgendb -f '$TEST_FILES/test_db.fasta' -o db/test2 -T db/test.taxid_map.tsv"
must_succeed "metabinkit_blastgendb -f '$TEST_FILES/test_db.fasta' -o db/test2 -T db/test.taxid_map.tsv -t 4"

must_succeed "metabinkit_blastgendb -f '$TEST_FILES/test_db.fasta' -o db/test2 -T db/test.taxid_map.tsv -t 4 -c"

must_fail "metabinkit_blast -f '$TEST_FILES/test_db.fasta' -D db/test &> /dev/null"
must_succeed "metabinkit_blast -f '$TEST_FILES/query.fasta' -D db/test -o res1"
must_succeed "metabinkit_blast -f '$TEST_FILES/query.fasta' -D db/test -o res2 -M 5"

echo 228297 > .postaxids.txt
must_succeed "metabinkit_blast -f '$TEST_FILES/query2.fasta' -D db/test -o res1"

# BLAST+ upgrade regression checks on output schema, staxid, and taxdb-backed ssciname resolution
must_succeed '[ "$(head -n 1 res1)" == "$(printf "qseqid\tevalue\tpident\tqcovs\tsaccver\tstaxid\tssciname\tsseqid")" ]'
must_succeed '[ $(wc -l < res1) -gt 1 ]'
must_succeed 'awk -F"\t" "NR>1 { if (NF != 8 || \$6 !~ /^[0-9]+$/ || \$7 == \"\" || \$7 == \"N/A\") exit 1 }" res1'

# Positive taxid filter (-P): must return hits, and every hit must have staxid == 228297
must_succeed "metabinkit_blast -f '$TEST_FILES/query2.fasta' -D db/test -o res_pos -P .postaxids.txt"
must_succeed '[ $(wc -l < res_pos) -eq 10 ]'
must_succeed 'awk -F"\t" "NR>1 { if (\$6 != 228297) exit 1 }" res_pos'

# Negative taxid filter (-N): must exclude 228297 while still returning hits for other taxids
must_succeed "metabinkit_blast -f '$TEST_FILES/query2.fasta' -D db/test -o res_neg -N .postaxids.txt"
must_succeed '[ $(wc -l < res_neg) -gt 1 ]'
must_succeed '[ $(awk -F"\t" "NR>1 && \$6 == 228297" res_neg | wc -l) -eq 0 ]'

must_fail "metabinkit_blast -f '$TEST_FILES/query2.fasta' -D db/test -o res1 -N .postaxids.txt -P .postaxids.txt &> /dev/null"

# End-to-end BLAST -> metabin integration test (catches BLAST output / metabin / TaxonKit interface drift)
must_succeed "metabin -i res1 -o e2e_bins -S 99.0 -G 97.0 -F 95.0 -A 90.0"
must_succeed '[ -s e2e_bins.tsv ]'
must_succeed 'grep -q "Eukaryota" e2e_bins.tsv'
must_succeed 'grep -q "Argopecten purpuratus" e2e_bins.tsv'

echo "Failed tests: $num_failed"
echo "Number of tests: $num_tests"
exit "$num_failed"
