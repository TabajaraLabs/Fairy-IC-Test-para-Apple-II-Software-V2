#!/bin/sh
# monta os programas da v14 (precisa de ca65/ld65). uso: monta_v14.sh PASTA_DE_SAIDA
set -e; cd "$(dirname "$0")"; O=$(mktemp -d)
m(){ ca65 $1.s -l $O/$1.lst -o $O/$1.o; ld65 -C $2.cfg $O/$1.o -o "$S/$3"; }
S=$1; m elhook_v5 hook TABHOOK.ENG; m tabeng_v1 eng TABENG.ENG; m ictester_v8 sys ICTESTER.SYSTEM; m ramtest_v1 eng RAMTEST.ENG
