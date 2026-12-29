#!/usr/bin/env python3
"""Use the reviewed Wang external API generator; no acquisition or compiler build."""
import argparse,os,pathlib,subprocess,sys
root=pathlib.Path(__file__).resolve().parent.parent
parser=argparse.ArgumentParser()
parser.add_argument("--wang-root",required=True,type=pathlib.Path)
parser.add_argument("--wang",required=True,type=pathlib.Path)
parser.add_argument("--project",type=pathlib.Path,default=root,help="reviewed checked HTTP package or exact source snapshot")
parser.add_argument("--check",action="store_true")
args=parser.parse_args()
tool=args.wang_root.resolve(strict=True)
command=[sys.executable,"-B",str(tool/"scripts/build-external-api-reference.py"),"--wang",str(args.wang.resolve(strict=True)),"--project",str(args.project.resolve(strict=True)),"--metadata",str(root/"docs/Metadata.json"),"--profile","wang-http-https-api"]
if args.check:command.append("--check")
subprocess.run(command,cwd=tool,check=True,timeout=120)
for name in ("inventory.json","search.json","en/index.html","zh-CN/index.html"):
    path=tool/"build/external-api-reference/wang-http-https-api"/name
    target=root/"docs/api"/name
    data=path.read_bytes()
    if len(data)>4*1024*1024:raise ValueError("output limit")
    if args.check:
        if target.read_bytes()!=data:raise ValueError("stale public API: "+name)
    else:
        target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(data)
