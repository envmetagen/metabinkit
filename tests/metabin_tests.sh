#!/usr/bin/env bash

PATH2SCRIPT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TEST_FILES="$PATH2SCRIPT/test_files"

set -u
source "$PATH2SCRIPT/tests_aux.sh"

TMP_WORK=$(mktemp -d)
trap 'rm -rf "$TMP_WORK"' EXIT
cd "$TMP_WORK" || exit 1

echo "*** metabin tests"

set +xe
must_fail "metabin &> /dev/null"
must_fail "metabin -i &> /dev/null"
must_fail "metabin -i _file_does_not_exist &> /dev/null"
must_fail "metabin -i '$TEST_FILES/in1.blast.tsv' --SpeciesBL _file_does_not_exist &> /dev/null"
must_fail "metabin -i '$TEST_FILES/in1.blast.tsv' --GenusBL _file_does_not_exist &> /dev/null"
must_fail "metabin -i '$TEST_FILES/in1.blast.tsv' --FamilyBL _file_does_not_exist &> /dev/null"
must_fail "metabin -i '$TEST_FILES/in1.blast.tsv' --FamilyBL &> /dev/null"

## percentage identity thresholds used
## 99 % for species level
## 97 % for genus level
## 95 % for family level
## 93 % for higher-than-family level;
must_succeed "metabin --version"
must_succeed "metabin -v"

# Missing R dependencies must report a clear error instead of crashing with library() error
if ! R_LIBS_USER=/nonexistent Rscript -e 'quit(status = !requireNamespace("optparse", quietly = TRUE))' 2>/dev/null; then
    must_succeed 'out=$(R_LIBS_USER=/nonexistent metabin --version 2>&1); rc=$?; [ $rc -ne 0 ] && echo "$out" | grep -q "Missing required R package(s):"'
fi

printf "woodiana\nelongatulus\n" > list1.lst

rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --no_mbk --TopSpecies 1 --SpeciesNegFilter list1.lst"
must_succeed '[ $(grep -c "woodiana" .metabin.test.out.tsv) -eq 0 ]'
must_succeed '[ $(grep -c "elongatulus" .metabin.test.out.tsv) -eq 0 ]'

rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --no_mbk --TopSpecies 1"
# check output
must_succeed "diff -q <(tail -n +2 .metabin.test.out.tsv | sort -k 1,1h) <(tail -n +2 '$TEST_FILES/out1.tsv' | sort -k1,1h)"

rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in2.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --no_mbk --TopSpecies 1"
must_succeed "diff -q <(tail -n +2 .metabin.test.out.tsv | sort) <(tail -n +2 '$TEST_FILES/out2.tsv' | sort)"

# in0.blast.tsv has NO K..S columns, so it exercises live TaxonKit taxonomy lookup.
# Verify K (domain/kingdom) is populated (catches TaxonKit / NCBI March 2025 rank regressions).
rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in0.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0"
must_succeed '[ $(awk -F"\t" "NR>1 && \$2 == \"Eukaryota\"" .metabin.test.out.tsv | wc -l) -gt 100 ]'
must_succeed '[ $(awk -F"\t" "NR>1 && \$2 == \"mbk:tnf\"" .metabin.test.out.tsv | wc -l) -eq 0 ]'

rm -f .metabin.test.out.* .metabin.test2.out.*
must_succeed "metabin -M -i '$TEST_FILES/in3.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --no_mbk --TopSpecies 1"
must_succeed "metabin -M -i '$TEST_FILES/in3_missing_taxids.blast.tsv' -o .metabin.test2.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --no_mbk --TopSpecies 1"
## Previous two runs should produce a table with the same number of lines
must_succeed '[ $(wc -l < .metabin.test.out.tsv) -eq $(wc -l < .metabin.test2.out.tsv) ]'

rm -f .metabin.test.out.*
must_succeed "metabin -i '$TEST_FILES/in4.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 80 --sp_discard_sp --sp_discard_num --sp_discard_mt2w -M"
must_succeed "metabin -i '$TEST_FILES/in4.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 80 --sp_discard_sp -M"
must_succeed "metabin -i '$TEST_FILES/in4.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 80 --sp_discard_num -M"
must_succeed "metabin -i '$TEST_FILES/in4.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 80 --sp_discard_mt2w -M --no_mbk --TopSpecies 1"
# check output
must_succeed "diff -q <(tail -n +2 .metabin.test.out.tsv | sort) <(tail -n +2 '$TEST_FILES/out4.tsv' | sort)"

# --rm_predicted tests (in5.blast.tsv)
rm -f .metabin.test.out.*
must_succeed "metabin -i '$TEST_FILES/in5.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 80 --sp_discard_mt2w -M --no_mbk --TopSpecies 1 --rm_predicted saccver"
must_succeed '[ $(grep -c "q_pred_" .metabin.test.out.tsv) -eq 0 ]'
must_succeed 'grep -q "q_normal.*Unio pictorum" .metabin.test.out.tsv'
must_succeed 'grep -q "q_mixed.*Scapharca broughtonii" .metabin.test.out.tsv'

# min_pident defined for mbk:tnf / mbk:nb-lca
rm -f .metabin.test.out.*
must_succeed "metabin -i '$TEST_FILES/in5.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 80 --sp_discard_mt2w --TopSpecies 1 --rm_predicted saccver"
must_succeed 'awk -F"\t" "\$1 == \"q_lca\" { if (\$3 == \"NA\" || \$3 == \"\" || \$10 != \"mbk:nb-lca\") exit 1 }" .metabin.test.out.tsv'

# Species-level filters (--sp_discard_sp/mt2w/num) must NOT drop queries from G/F/HTF/unbinned output
rm -f .metabin.test.out.*
must_succeed "metabin -i '$TEST_FILES/in6_sp_filter.blast.tsv' -o .metabin.test.out -S 98 -G 95 -F 92 -A 70 --sp_discard_sp --sp_discard_mt2w --sp_discard_num"
must_succeed '[ $(tail -n +2 .metabin.test.out.tsv | wc -l) -eq 5 ]'
must_succeed 'grep -qE "^ASV_2[[:space:]].*Eukaryota" .metabin.test.out.tsv'
must_succeed 'grep -qE "^ASV_3[[:space:]].*Eukaryota[[:space:]]+Annelida[[:space:]]+Polychaeta" .metabin.test.out.tsv'
must_succeed 'grep -qE "^ASV_1[[:space:]].*Eukaryota[[:space:]]+Annelida[[:space:]]+Polychaeta" .metabin.test.out.tsv'

#############################
## blacklisting (exercises taxonkit_children.sh)
# familiesBL: Bivalvia (non-integer text file must fail)
must_fail "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --FamilyBL '$TEST_FILES/disabled.taxa.txt'"

rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --FamilyBL '$TEST_FILES/families2exclude.txt'"
must_succeed '[ $(grep -c "Unionidae" .metabin.test.out.tsv) -eq 0 ]'

rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --GenusBL '$TEST_FILES/genera2exclude.txt'"

# 1069815 Sinanodonta woodiana
rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --SpeciesBL '$TEST_FILES/ids2exclude.txt'"
must_succeed '[ $(grep -c "Sinanodonta woodiana" .metabin.test.out.tsv) -eq 0 ]'

# GeneraBL=Corbicula
rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --SpeciesBL '$TEST_FILES/ids2exclude.txt' --GenusBL '$TEST_FILES/genera2exclude.txt'"
must_succeed '[ $(grep -c "Sinanodonta woodiana" .metabin.test.out.tsv) -eq 0 ]'

## FilterFile and FilterCol
echo 45949 > ./blacklist.txt
rm -f .metabin.test.out.*
must_succeed "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --FilterFile ./blacklist.txt --FilterCol taxids"
must_succeed '[ $(grep -c "Corbicula fluminea" .metabin.test.out.tsv) -eq 0 ]'

## File not present or not given
must_fail "metabin -i '$TEST_FILES/in1.blast.tsv' --FilterFile &> /dev/null"
must_fail "metabin -i '$TEST_FILES/in1.blast.tsv' --FilterFile _file_does_not_exist &> /dev/null"

must_fail "metabin -i '$TEST_FILES/in1.blast.short.tsv' -o .metabin.test.out --FilterFile '$TEST_FILES/in1.blast.short.excludeIDs.txt' &> /dev/null"

rm -f .metabin.test.out.*
must_succeed "metabin -i '$TEST_FILES/in1.blast.short.tsv' --FilterFile '$TEST_FILES/in1.blast.short.excludeIDs.txt' -o .metabin.test.out --FilterCol saccver"
must_succeed '[ $(grep -cE "^query1[[:space:]]" .metabin.test.out.tsv) -eq 0 ]'

rm -f .metabin.test.out.*
must_succeed "metabin -i '$TEST_FILES/in1.blast.short.tsv' --FilterFile '$TEST_FILES/in1.blast.short.exclude_single_ID.txt' -o .metabin.test.out --FilterCol saccver"
must_succeed '[ $(grep -cE "^query1[[:space:]]" .metabin.test.out.tsv) -eq 1 ]'
must_succeed '[ $(grep -cE "^query18[[:space:]]" .metabin.test.out.tsv) -eq 0 ]'

# column not present
must_fail "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --FilterFile ./blacklist.txt --FilterCol taxids_typo"
must_fail "metabin -M -i '$TEST_FILES/in1.blast.tsv' -o .metabin.test.out -S 99.0 -G 97.0 -F 95.0 -A 93.0 --FilterFile ./blacklist.txt --FilterCol "

echo "Failed tests: $num_failed"
echo "Number of tests: $num_tests"
exit "$num_failed"
