#!/usr/bin/env python3
"""Independent tiny PUT peer; one strict 100 then 201, no remote service."""
import os,pathlib,socket,subprocess,tempfile,threading,time
ROOT=pathlib.Path(__file__).resolve().parent.parent
FINAL=b'HTTP/1.1 201 Created\r\nLocation: hdfs://nn:8020/path\r\nContent-Length: 0\r\n\r\n'
INTERIM=b'HTTP/1.1 100 Continue\r\n\r\n'
def take(conn,n):
    result=bytearray()
    while len(result)<n:
        part=conn.recv(n-len(result));assert part;result.extend(part)
    return bytes(result)
def peer(listener,mode,errors):
    try:
        conn,_=listener.accept()
        with conn:
            conn.settimeout(3);head=bytearray()
            while not head.endswith(b'\r\n\r\n'):
                assert len(head)<65536;head.extend(take(conn,1))
            line,*raw=head[:-4].decode('ascii').split('\r\n');assert line=='PUT /create HTTP/1.1';headers={}
            for item in raw:k,v=item.split(':',1);k=k.lower();assert k not in headers;headers[k]=v.strip()
            assert headers.get('expect') is None and headers['content-length']=='4' and take(conn,4)==bytes.fromhex('00ff807f')
            wire=INTERIM+FINAL
            if mode=='final_only':wire=FINAL
            if mode=='early_reject':wire=b'HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n'
            if mode=='double':wire=INTERIM+INTERIM+FINAL
            if mode=='framing':wire=b'HTTP/1.1 100 Continue\r\nContent-Length: 0\r\n\r\n'+FINAL
            if mode=='malformed':wire=b'HTTP/1.1 100 Continue\r\nBad Header\r\n\r\n'+FINAL
            if mode=='switching':wire=b'HTTP/1.1 101 Switching Protocols\r\n\r\n'+FINAL
            if mode=='truncate':wire=INTERIM+b'HTTP/1.1 201 Created\r\nContent-Length: 4\r\n\r\nX'
            if mode=='duplicate_location':wire=INTERIM+FINAL.replace(b'Content-Length:',b'location: hdfs://wrong:8020/path\r\nContent-Length:')
            if mode=='valid':conn.sendall(wire[:9]);time.sleep(.01);conn.sendall(wire[9:len(INTERIM)]);time.sleep(.01);conn.sendall(wire[len(INTERIM):])
            else:conn.sendall(wire)
        listener.settimeout(.15)
        try:extra,_=listener.accept();extra.close();raise AssertionError('unexpected retry')
        except TimeoutError:pass
    except BaseException as e:errors.append(e)
def main():
    compiler=os.environ.get('WANG_GATE_COMPILER','wang')
    with tempfile.TemporaryDirectory(prefix='wang-http-put-') as output:
        subprocess.run([compiler,'build',str(ROOT/'integration/ContinuePutPeer.wang'),'-o',output],check=True,timeout=60);native=pathlib.Path(output)/('wang-http.exe' if os.name=='nt' else 'wang-http');assert native.is_file()
        for lane in ('vm','native'):
            for mode in ('valid','final_only','early_reject','double','framing','malformed','switching','truncate','duplicate_location','default_refusal'):
                errors=[]
                with socket.socket() as listener:
                    listener.bind(('127.0.0.1',0));listener.listen(2);listener.settimeout(4);endpoint=f'127.0.0.1:{listener.getsockname()[1]}'
                    t=threading.Thread(target=peer,args=(listener,mode,errors));t.start();command=[compiler,'run',str(ROOT/'integration/ContinuePutPeer.wang'),'--',mode,endpoint] if lane=='vm' else [str(native),mode,endpoint];result=subprocess.run(command,capture_output=True,timeout=10);t.join(5);assert not t.is_alive() and not errors,(lane,mode,errors);assert result.returncode==0,(lane,mode,result.returncode,result.stderr.decode(errors='replace'));print(lane,mode,'PASS',flush=True)
if __name__=='__main__':main()
