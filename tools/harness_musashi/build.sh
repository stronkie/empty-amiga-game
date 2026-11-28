#!/bin/sh
# the 68000 test harness (Musashi + A500 stub, from Stronkie Soft Dev Tycoon)
cd "$(dirname "$0")"
gcc -O2 -w -Imusashi -DM68K_INSTRUCTION_HOOK=M68K_OPT_SPECIFY_HANDLER '-DM68K_INSTRUCTION_CALLBACK(pc)=hook(pc)' -DM68K_ILLG_HAS_CALLBACK=M68K_OPT_SPECIFY_HANDLER '-DM68K_ILLG_CALLBACK(op)=illg(op)' -o amiga amiga.c musashi/m68kcpu.c musashi/m68kops.c musashi/m68kdasm.c musashi/softfloat/softfloat.c -lm
