import re, sys, json
log=open(sys.argv[1]).read()
# Final stat, after check, includes the flattened module or full design hierarchy.
chunk=log.rsplit("=== design hierarchy ===",1)[-1] if sys.argv[2]=="full" else log.rsplit("=== fpga_pipelined_top ===",1)[-1]
summary=chunk.split("Estimated number of LCs:",1)
assert len(summary)==2, "No estimated logic cell summary"
c={k:int(v) for k,v in re.findall(r"^\s+([A-Z][A-Z0-9_]*)\s+(\d+)\s*$",summary[0],re.M)}
# Older Yosys releases place count before cell name.
if not any(c.get("LUT"+str(i),0) for i in range(1,7)):
    c={k:int(v) for v,k in re.findall(r"^\s+(\d+)\s+([A-Z][A-Z0-9_]*)\s*$",summary[0],re.M)}
assert any(c.get("LUT"+str(i),0) for i in range(1,7)), "No LUT primitive counts"
assert c.get("DSP48E1",0)==0, "Unexpected DSP use"
print(sys.argv[2], "MAPPED_PRIMITIVES",json.dumps(c,sort_keys=True))
print(sys.argv[2], "LUT1_TO_LUT6",sum(c.get("LUT"+str(i),0) for i in range(1,7)))
print(sys.argv[2], "ESTIMATED_LCs",int(summary[1].split()[0]))
print(sys.argv[2], "FF",sum(v for k,v in c.items() if k.startswith(("FD","LD"))))
