#!/usr/bin/env python3
"""Independent loopback-only HTTP peer: no credentials, providers or downloads."""
import asyncio
import pathlib
import subprocess
import sys

async def gate(binary, mode):
    expected = 32 if mode == "good32" else 8 if mode in ("good", "mixed") else 4 if mode == "pressure" else 0 if mode == "preflight" else 1
    arrived = set()
    errors = []
    active = 0
    peak = 0
    thread_peak = 0
    samples = 0
    ready = asyncio.Event()
    pending = set()

    def response(i):
        body = bytes((255, 0, i))
        if mode == "pressure":
            body = bytes((255-j%256+i)%256 for j in range(65537))
            return b"HTTP/1.1 200 OK\r\nContent-Length: 65537\r\n\r\n" + body
        if mode in ("good", "good32") or i == 0:
            return b"HTTP/1.1 200 OK\r\nContent-Length: 3\r\n\r\n" + body
        if i == 1:
            return b"HTTP/1.1 200 OK\r\nContent-Type: x/a\r\ncontent-type: x/b\r\nContent-Length: 3\r\n\r\n" + body
        if i == 2:
            return b"HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\n" + body
        if i == 3:
            return b"HTTP/1.1 200 OK\r\nContent-Length: 500\r\n\r\n" + b"x"*500
        if i == 4:
            return b"HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n1\r\n" + body[:1] + b"\r\n2\r\n" + body[1:] + b"\r\n0\r\n\r\n"
        if i == 5:
            return b"HTTP/1.1 200 OK\r\nContent-Length: 3\r\nTransfer-Encoding: chunked\r\n\r\n" + body
        if i == 6:
            return b"HTTP/1.1 503 Service Unavailable\r\nContent-Length: 3\r\n\r\n" + body
        return b"HTTP/1.1 200 OK\r\nContent-Length: 3\r\n\r\n"

    async def handler(reader, writer):
        nonlocal active, peak
        task = asyncio.current_task()
        pending.add(task)
        entered = False
        try:
            header = await asyncio.wait_for(reader.readuntil(b"\r\n\r\n"), 1)
            lines = header[:-4].split(b"\r\n")
            method, path, version = lines[0].split()
            i = int(path.rsplit(b"/",1)[-1])
            assert method == b"POST" and version == b"HTTP/1.1" and path == f"/job/{i}".encode()
            assert i < expected and i not in arrived
            headers = {}
            for line in lines[1:]:
                key, val = line.split(b":",1)
                key = key.lower()
                assert key not in headers
                headers[key] = val.strip()
            assert headers[b"content-length"] == (b"131073" if mode=="pressure" else b"3")
            assert headers[b"content-type"] == b"application/octet-stream"
            assert headers[b"connection"] == b"close"
            assert not any(x in headers for x in (b"authorization", b"cookie", b"x-api-key"))
            if mode == "pressure":
                # Deliberately delay reads and consume at bounded windows. This
                # is paced pressure, not an assertion of kernel EAGAIN.
                await asyncio.sleep(.08)
                consumed=0
                while consumed<131073:
                    data=await reader.readexactly(min(4096,131073-consumed))
                    assert data==bytes((j+i)%256 for j in range(consumed,consumed+len(data)))
                    consumed+=len(data)
                    await asyncio.sleep(.001)
            else:
                assert await reader.readexactly(3) == bytes((0,255,i))
            arrived.add(i)
            active += 1
            entered = True
            peak = max(peak,active)
            if len(arrived) == expected:
                ready.set()
            # No response until every request has independently reached the
            # one peer event loop, proving real simultaneous in-flight work.
            await asyncio.wait_for(ready.wait(), 2)
            if mode in ("timeout","cancel"):
                await asyncio.sleep(.45)
                return
            await asyncio.sleep(.09)
            data = response(i)
            parts=(data[:11],data[11:31]) + tuple(data[k:k+8192] for k in range(31,len(data),8192)) if mode=="pressure" else (data[:11],data[11:31],data[31:])
            for part in parts:
                writer.write(part)
                await writer.drain()
                await asyncio.sleep(.004 + (i%3)*.002)
        except (BrokenPipeError, ConnectionResetError):
            if mode not in ("mixed","timeout","cancel"):
                errors.append("unexpected peer disconnect")
        except (asyncio.CancelledError, asyncio.IncompleteReadError) as e:
            if mode not in ("timeout","cancel"):
                errors.append(type(e).__name__)
        except Exception as e:
            errors.append(repr(e))
        finally:
            if entered:
                active -= 1
            writer.close()
            try:
                await writer.wait_closed()
            except (BrokenPipeError,ConnectionResetError):
                pass
            pending.discard(task)

    server = await asyncio.start_server(handler,"127.0.0.1",0)
    port = server.sockets[0].getsockname()[1]
    child = await asyncio.create_subprocess_exec(str(binary),mode,str(port),stdout=asyncio.subprocess.PIPE,stderr=asyncio.subprocess.PIPE)
    async def sample():
        nonlocal thread_peak,samples
        while child.returncode is None:
            try:
                if sys.platform == "darwin":
                    result = subprocess.run(["/bin/ps","-M","-p",str(child.pid)],capture_output=True,text=True,timeout=.3)
                    n = max(0,len(result.stdout.strip().splitlines())-1)
                elif sys.platform.startswith("linux"):
                    n = int(next(x.split(":")[1] for x in pathlib.Path(f"/proc/{child.pid}/status").read_text().splitlines() if x.startswith("Threads:")))
                else:
                    break
                if n:
                    samples += 1
                    thread_peak = max(thread_peak,n)
            except (FileNotFoundError,ProcessLookupError,StopIteration,subprocess.TimeoutExpired):
                pass
            await asyncio.sleep(.015)
    sampler = asyncio.create_task(sample())
    try:
        out, err = await asyncio.wait_for(child.communicate(),5)
        await sampler
        assert child.returncode == 0, (mode,out,err)
        assert out.decode().strip() == f"cooperative-{mode}-ok",out
        await asyncio.sleep(.03)
        assert not errors,errors
        assert len(arrived)==expected,(mode,arrived)
        assert peak == expected,(mode,peak,expected)
        print(f"{mode}: requests={len(arrived)} peer_peak_in_flight={peak} client_sampled_thread_rows_peak={thread_peak} samples={samples}")
    finally:
        if child.returncode is None:
            child.kill()
            await child.wait()
        if not sampler.done():
            sampler.cancel()
        server.close();await server.wait_closed()
        for task in list(pending):
            task.cancel()
        if pending:
            await asyncio.gather(*list(pending),return_exceptions=True)

async def main():
    binary=pathlib.Path(sys.argv[1]).resolve(strict=True)
    for mode in (sys.argv[2:] or ("good","mixed","pressure","timeout","cancel","preflight")):
        await gate(binary,mode)
if __name__=="__main__":
    asyncio.run(main())
