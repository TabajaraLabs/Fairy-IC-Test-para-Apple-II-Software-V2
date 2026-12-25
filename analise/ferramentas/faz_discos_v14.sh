#!/bin/sh
# gera as imagens da v14. uso: faz_discos_v14.sh PASTA_DOS_ARQUIVOS PASTA_DE_SAIDA   (os disquetes tem o mesmo nome de volume: podem ser trocados no drive)
set -e; H=$(cd "$(dirname "$0")" && pwd); D=$1; S=$2; B=$(ls "$H"/../../nova_versao/IC_Tester_ProDOS_v1*.po "$H"/../../nova_versao/arquivo/IC_Tester_ProDOS_v13.po 2>/dev/null | head -1)
C="$D/PRODOS:FF:0 $D/ICTESTER.SYSTEM:FF:2000 $D/QUIT.SYSTEM:FF:2000"; T="$D/TEST.2:06:800"; M="$D/CMOS.2:06:800"; H2="$D/HMOS.2:06:800"
E1="$D/TABHOOK.ENG:06:4300 $D/TABENG.ENG:06:800"; R="$D/RAMTEST.ENG:06:800"; L7="$D/TAB74.LIB:06:1500"; L4="$D/TAB40.LIB:06:1500"; LI="$D/TABINT.LIB:06:1500"
python3 "$H/mkpo_v3.py" "$S/IC_Tester_v14_disco1_TTL_HC.po" ICTESTER $C $T $H2 $E1 $R $L7 $LI --boot "$B"
python3 "$H/mkpo_v3.py" "$S/IC_Tester_v14_disco2_CMOS.po" ICTESTER $C $M $E1 $R $L4 $LI "$D/ICTDIAG.SYSTEM:FF:2000" --boot "$B"
python3 "$H/mkpo_v3.py" "$S/IC_Tester_v14_completo_800K.po" ICTESTER $C $T $M $H2 $E1 $R $L7 $L4 $LI "$D/ICTDIAG.SYSTEM:FF:2000" --blocos 1600 --boot "$B"
