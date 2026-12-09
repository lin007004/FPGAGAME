#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
variant=${1:-100t}
toolchain=${OPENXC7_DIR:?Set OPENXC7_DIR to the extracted openXC7 toolchain}
case "$variant" in
  100t) part=xc7a100tcsg324-1 ;;
  50t) part=xc7a50tcsg324-1 ;;
  *) echo 'Use 100t or 50t' >&2; exit 2 ;;
esac
source "$toolchain/environment"
output="$root/build/$variant"
mkdir -p "$output"
cd "$root/rtl"
yosys -Q -l "$output/synthesis.log" -p "read_verilog -sv *.v; synth_xilinx -family xc7 -top nexys_riot -flatten; check -assert; write_json \"$output/riot.json\"" > /dev/null
cd "$output"
nextpnr-xilinx --device "$part" --seed "${ROUTE_SEED:-3}" --freq 100 -o "xdc=$root/constraints/nexys_a7.xdc" -o fasm=riot.fasm --json riot.json --report timing.json > route.log 2>&1
db="$toolchain/share/nextpnr/external/prjxray-db/artix7"
fasm2frames --part "$part" --db-root "$db" riot.fasm > riot.frames
xc7frames2bit --part_file "$db/$part/part.yaml" --part_name "$part" --frm_file riot.frames --output_file "riot_nexys_a7_$variant.bit"
