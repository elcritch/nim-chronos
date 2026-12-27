## TLS client tests for the LibreSSL that macOS ships. Run on macOS with
## -d:chronosSystemLibreSSL.
import std/[importutils, os, osproc, streams, strutils, tempfiles, unittest]
import chronos
import chronos/apps/http/httpclient
import chronos/streams/openssl/libressl

const OpenSsl = "/usr/bin/openssl"

type Peer = object
  process: Process
  port: Port
  log: string

proc freePort(): Port =
  let listener = createStreamServer(initTAddress("127.0.0.1:0"))
  result = listener.localAddress.port
  waitFor listener.closeWait()

proc startPeer(dir, version: string): Peer =
  # s_server sends each input line to the client, except that "r" asks for
  # renegotiation. It exits on "Q" or when its input closes.
  result.port = freePort()
  result.log = dir / "server.log"
  let command = quoteShellCommand([OpenSsl, "s_server", version,
    "-accept", $result.port, "-cert", dir / "tls.pem", "-key", dir / "tls.key",
    "-alpn", "http/1.1", "-msg"])
  result.process = startProcess("/bin/sh",
    args = ["-c", "exec " & command & " > " & quoteShell(result.log) & " 2>&1"])

proc send(peer: Peer, line: string) =
  peer.process.inputStream.write(line & "\n")
  peer.process.inputStream.flush()

proc stop(peer: Peer) =
  peer.process.terminate()
  discard peer.process.waitForExit()
  peer.process.close()

proc address(peer: Peer): TransportAddress =
  initTAddress("127.0.0.1", peer.port)

proc open(address: TransportAddress, name: string, roots: TrustAnchorStore,
    flags: set[TLSFlags] = {}): Future[TLSAsyncStream] {.async.} =
  let deadline = Moment.now() + 10.seconds
  while true:
    try:
      let transport = await connect(address)
      return newTLSClientAsyncStream(newAsyncStreamReader(transport),
        newAsyncStreamWriter(transport), name, flags = flags,
        trustAnchors = roots, alpnProtocols = ["h2", "http/1.1"])
    except TransportError as exc:
      if Moment.now() > deadline: raise exc
      await sleepAsync(20.milliseconds)

proc closePair(tls: TLSAsyncStream) {.async.} =
  await tls.writer.closeWait()
  await tls.reader.closeWait()
  await tls.writer.wsource.closeWait()
  await tls.reader.rsource.closeWait()
  await tls.reader.tsource.closeWait()

proc negotiatedVersion(stream: TLSAsyncStream): cint =
  privateAccess(TLSStreamReader)
  privateAccess(typeof(stream.reader.link))
  let state = stream.reader.link.session
  privateAccess(typeof(state))
  privateAccess(typeof(state.native))
  SSL_version(state.native.handle)

proc accepts(address: TransportAddress, name: string, roots: TrustAnchorStore,
    flags: set[TLSFlags] = {}): Future[bool] {.async.} =
  let client = await address.open(name, roots, flags)
  try:
    await client.handshake()
    result = true
  except TLSStreamProtocolError:
    discard
  await client.closePair()

proc exchange(peer: Peer, roots: TrustAnchorStore, version: TLSVersion,
    renegotiate = false) {.async.} =
  let client = await peer.address.open("localhost", roots)
  await client.writer.write("ping\n")
  doAssert client.negotiatedVersion() == cint(version)
  doAssert client.getSelectedAlpnProtocol() == "http/1.1"
  peer.send("first")
  doAssert (await client.reader.readLine(sep = "\n")) == "first"
  if renegotiate:
    peer.send("r")
    # s_server drops input that arrives together with a command.
    while "HelloRequest" notin readFile(peer.log):
      await sleepAsync(20.milliseconds)
  peer.send("second")
  doAssert (await client.reader.readLine(sep = "\n")) == "second"
  await client.closePair()

proc createIdentity(dir: string) =
  let (output, status) = execCmdEx("openssl " & quoteShellCommand([
    "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "1",
    "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
    "-out", dir / "tls.pem", "-keyout", dir / "tls.key"]))
  doAssert status == 0, output

proc runTests() =
  let dir = createTempDir("chronos-libressl-", "")
  let otherDir = createTempDir("chronos-libressl-", "")
  defer:
    removeDir(dir)
    removeDir(otherDir)
  createIdentity(dir)
  createIdentity(otherDir)
  let
    roots = TrustAnchorStore.new(readFile(dir / "tls.pem"))
    otherRoots = TrustAnchorStore.new(readFile(otherDir / "tls.pem"))

  suite "Chronos system LibreSSL stream":
    test "exchanges data over TLS 1.3":
      let peer = startPeer(dir, "-tls1_3")
      defer: peer.stop()
      waitFor peer.exchange(roots, TLSVersion.TLS13).wait(10.seconds)

    test "ignores renegotiation requests over TLS 1.2":
      let peer = startPeer(dir, "-tls1_2")
      defer: peer.stop()
      waitFor peer.exchange(roots, TLSVersion.TLS12, renegotiate = true).
        wait(10.seconds)
      check readFile(peer.log).count("ClientHello") == 1

    test "checks the issuer and the peer name independently":
      let peer = startPeer(dir, "-tls1_2")
      defer: peer.stop()
      proc accepts(name: string, roots: TrustAnchorStore,
          flags: set[TLSFlags] = {}): bool =
        waitFor peer.address.accepts(name, roots, flags).wait(10.seconds)
      check accepts("localhost", roots)
      check not accepts("other.example", roots)
      check not accepts("localhost", otherRoots)
      check accepts("localhost", otherRoots, {TLSFlags.NoVerifyHost})
      check not accepts("other.example", otherRoots, {TLSFlags.NoVerifyHost})
      check accepts("other.example", roots, {TLSFlags.NoVerifyServerName})

    test "does not fall back to the trust settings of macOS":
      # macOS trusts this public site, but the supplied roots do not. Only a
      # current public certificate reaches Apple's fallback in LibreSSL.
      let addresses = resolveTAddress("badssl.com:443", AddressFamily.IPv4)
      proc accepts(flags: set[TLSFlags]): bool =
        waitFor accepts(addresses[0], "badssl.com", roots, flags).
          wait(10.seconds)
      check accepts({TLSFlags.NoVerifyHost})
      check not accepts({})

runTests()
