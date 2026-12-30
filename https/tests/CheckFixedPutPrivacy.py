#!/usr/bin/env python3
"""External fixed PUT owner cannot read/reflectively construct the private TLS pipe."""
import os,pathlib,subprocess,tempfile
ROOT=pathlib.Path(__file__).resolve().parent.parent
compiler=os.environ.get("WANG_GATE_COMPILER","wang")
start='import WangHttps;\nfn main(){const stream=WangHttps.OpenFixedLengthPut("https://fixture.example:443/object",Map.New(),4,"127.0.0.1:443","fixture.example",Bytes.New(0),100,128);'
with tempfile.TemporaryDirectory(prefix="wang-http-fixed-private-") as temp:
    root=pathlib.Path(temp);(root/"src").mkdir()
    (root/"wang.toml").write_text('[package]\nname="fixed-private"\nversion="0.1.0"\nentry="src/Main.wang"\n[dependencies]\nWangHttps={path="'+str(ROOT)+'"}\n')
    for expression in ['Assert(stream.pipe.Socket==-1);','Reflect.FieldSet(stream,"pipe",1);','const other=Reflect.New("FixedLengthPut");']:
        (root/"src/Main.wang").write_text(start+expression+'}\n')
        run=subprocess.run([compiler,"check",str(root)],capture_output=True,text=True,timeout=30)
        diagnostic=run.stdout+run.stderr;assert run.returncode and 'E_PRIVATE_FIELD_SCOPE' in diagnostic,diagnostic
    (root/"src/Main.wang").write_text(start+'Assert(!Reflect.Fields("FixedLengthPut").Contains("pipe"));}\n')
    subprocess.run([compiler,"run",str(root)],check=True,timeout=30)
print("fixed owner private direct/reflect/construct refusal PASS")
