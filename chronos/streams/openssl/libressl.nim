## Bindings to the LibreSSL that macOS ships, for TLS clients.
##
## Apple provides neither headers nor linker stubs for this library, so these
## declarations load it at runtime. The versioned names select the LibreSSL 3.3
## ABI used since macOS 13. Apple keeps an ABI's dylibs in place when it ships a
## newer one, and aborts processes that load the unversioned names.
##
## This module provides the subset of `bindings` that `tlsstream` uses.
when not defined(macosx):
  {.error: "-d:chronosSystemLibreSSL requires macOS".}

const
  libssl = "/usr/lib/libssl.48.dylib"
  libcrypto = "/usr/lib/libcrypto.46.dylib"

  SSL_ERROR_WANT_READ* = cint(2)
  SSL_ERROR_WANT_WRITE* = cint(3)
  SSL_ERROR_ZERO_RETURN* = cint(6)
  SSL_VERIFY_PEER = cint(1)
  SSL_CTRL_OPTIONS = cint(32)
  SSL_CTRL_SET_TLSEXT_HOSTNAME = cint(55)
  SSL_CB_HANDSHAKE_DONE = cint(0x20)
  SSL_OP_CIPHER_SERVER_PREFERENCE = clong(0x00400000)
  SSL3_FLAGS_NO_RENEGOTIATE_CIPHERS = clong(1)
  X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS = cuint(4)
  X509_V_FLAG_LEGACY_VERIFY = culong(0x00400000)
  X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT = cint(2)
  X509_V_ERR_DEPTH_ZERO_SELF_SIGNED_CERT = cint(18)
  X509_V_ERR_SELF_SIGNED_CERT_IN_CHAIN = cint(19)
  X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT_LOCALLY = cint(20)
  X509_V_ERR_UNABLE_TO_VERIFY_LEAF_SIGNATURE = cint(21)
  X509_V_ERR_CERT_REJECTED = cint(28)
  PEM_R_NO_START_LINE = culong(108)

type
  Ssl3State = object
    flags: clong
  # The start of `struct ssl_st`, up to the state holding the connection flags.
  SslObj = object
    version: cint
    meth, readBio, writeBio, handshakeBio: pointer
    server: cint
    s3: ptr Ssl3State
  CtxObj = object
  CertObj = object
  KeyObj = object
  StoreObj = object
  StoreCtxObj = object
  ParamObj = object
  BioObj = object
  Ssl* = ptr SslObj
  Ctx* = ptr CtxObj
  Cert* = ptr CertObj
  Key* = ptr KeyObj
  Store* = ptr StoreObj
  StoreCtx* = ptr StoreCtxObj
  Bio* = ptr BioObj
  VerifyCallback = proc(ok: cint, chain: StoreCtx): cint {.
    cdecl, gcsafe, raises: [].}
  ChainCallback = proc(chain: StoreCtx, arg: pointer): cint {.
    cdecl, gcsafe, raises: [].}
  InfoCallback = proc(ssl: Ssl, where, ret: cint) {.cdecl, gcsafe, raises: [].}

static:
  doAssert offsetOf(SslObj, s3) == 48

{.push cdecl, importc, raises: [], gcsafe.}
{.push dynlib: libssl.}
proc TLS_method(): pointer
proc SSL_CTX_new(meth: pointer): Ctx
proc SSL_CTX_free*(ctx: Ctx)
proc SSL_CTX_ctrl(ctx: Ctx, cmd: cint, larg: clong, parg: pointer): clong
proc SSL_CTX_set_min_proto_version(ctx: Ctx, version: uint16): cint
proc SSL_CTX_set_max_proto_version(ctx: Ctx, version: uint16): cint
proc SSL_CTX_set_info_callback(ctx: Ctx, callback: InfoCallback)
proc SSL_CTX_set_verify(ctx: Ctx, mode: cint, callback: VerifyCallback)
proc SSL_CTX_set_cert_verify_callback(ctx: Ctx, callback: ChainCallback,
    arg: pointer)
proc SSL_CTX_load_verify_locations(ctx: Ctx, file, dir: cstring): cint
proc SSL_CTX_set_alpn_protos(ctx: Ctx, protos: ptr byte, len: cuint): cint
proc SSL_CTX_use_PrivateKey*(ctx: Ctx, key: Key): cint
proc SSL_CTX_use_certificate*(ctx: Ctx, cert: Cert): cint
proc SSL_CTX_add1_chain_cert*(ctx: Ctx, cert: Cert): cint
proc SSL_CTX_check_private_key*(ctx: Ctx): cint
proc SSL_CTX_get_cert_store*(ctx: Ctx): Store
proc SSL_new(ctx: Ctx): Ssl
proc SSL_free*(ssl: Ssl)
proc SSL_ctrl(ssl: Ssl, cmd: cint, larg: clong, parg: pointer): clong
proc SSL_version*(ssl: Ssl): cint
proc SSL_set_bio(ssl: Ssl, input, output: Bio)
proc SSL_set_connect_state(ssl: Ssl)
proc SSL_set_hostflags(ssl: Ssl, flags: cuint)
proc SSL_get0_param(ssl: Ssl): ptr ParamObj
proc SSL_get0_alpn_selected(ssl: Ssl, data: ptr cstring, len: ptr cuint)
proc SSL_do_handshake*(ssl: Ssl): cint
proc SSL_get_error*(ssl: Ssl, ret: cint): cint
proc SSL_read*(ssl: Ssl, data: pointer, len: cint): cint
proc SSL_write*(ssl: Ssl, data: pointer, len: cint): cint
proc SSL_shutdown*(ssl: Ssl): cint
proc SSL_get_rbio*(ssl: Ssl): Bio
proc SSL_get_wbio*(ssl: Ssl): Bio
{.pop.}

{.push dynlib: libcrypto.}
proc d2i_AutoPrivateKey(key: ptr Key, data: ptr ptr byte, len: clong): Key
proc d2i_X509(cert: ptr Cert, data: ptr ptr byte, len: clong): Cert
proc EVP_PKEY_free*(key: Key)
proc X509_free*(cert: Cert)
proc X509_STORE_add_cert*(store: Store, cert: Cert): cint
proc X509_STORE_set_flags(store: Store, flags: culong): cint
proc X509_STORE_CTX_get_error(chain: StoreCtx): cint
proc X509_STORE_CTX_set_error(chain: StoreCtx, error: cint)
proc X509_VERIFY_PARAM_set1_host(param: ptr ParamObj, name: cstring,
    len: csize_t): cint
proc X509_VERIFY_PARAM_set1_ip_asc(param: ptr ParamObj, ip: cstring): cint
proc X509_verify_cert(chain: StoreCtx): cint
proc BIO_s_mem(): pointer
proc BIO_new(meth: pointer): Bio
proc BIO_new_mem_buf*(data: pointer, len: cint): Bio
proc BIO_free*(bio: Bio): cint
proc BIO_ctrl_pending*(bio: Bio): csize_t
proc BIO_read*(bio: Bio, data: pointer, len: cint): cint
proc BIO_write*(bio: Bio, data: pointer, len: cint): cint
proc PEM_read_bio*(bio: Bio, name, header: ptr cstring, data: ptr ptr byte,
    length: ptr clong): cint
proc CRYPTO_free(p: pointer)
proc ERR_clear_error*()
proc ERR_get_error*(): culong
proc ERR_peek_last_error(): culong
proc ERR_error_string_n*(code: culong, buf: cstring, len: csize_t)
{.pop.}
{.pop.}

{.push raises: [].}

proc OPENSSL_free*(p: pointer) = CRYPTO_free(p)

proc sigils_pem_end*(): cint =
  cint((ERR_peek_last_error() and 0xfff) == PEM_R_NO_START_LINE)

proc sigils_key*(data: ptr byte, len: clong): Key =
  var next = data
  result = d2i_AutoPrivateKey(nil, addr next, len)
  if cast[int](next) != cast[int](data) + len:
    EVP_PKEY_free(result)
    result = nil

proc sigils_cert*(data: ptr byte, len: clong): Cert =
  var next = data
  result = d2i_X509(nil, addr next, len)
  if cast[int](next) != cast[int](data) + len:
    X509_free(result)
    result = nil

proc sigils_context*(): Ctx = SSL_CTX_new(TLS_method())

proc ignoreRenegotiation(ssl: Ssl, where, ret: cint) {.cdecl, gcsafe.} =
  # LibreSSL 3.3 has no SSL_OP_NO_RENEGOTIATION. This flag makes it ignore a
  # HelloRequest, but starting the handshake clears it.
  if (where and SSL_CB_HANDSHAKE_DONE) != 0:
    ssl.s3.flags = ssl.s3.flags or SSL3_FLAGS_NO_RENEGOTIATE_CIPHERS

proc sigils_options*(ctx: Ctx, low, high, server, prefer: cint,
    sessions: clong): cint =
  # LibreSSL 3.3 cannot provide the configured ticket policy for servers.
  if server != 0: return
  if SSL_CTX_set_min_proto_version(ctx, uint16(low)) != 1 or
      SSL_CTX_set_max_proto_version(ctx, uint16(high)) != 1:
    return
  if prefer != 0:
    discard SSL_CTX_ctrl(ctx, SSL_CTRL_OPTIONS,
      SSL_OP_CIPHER_SERVER_PREFERENCE, nil)
  SSL_CTX_set_info_callback(ctx, ignoreRenegotiation)
  1

# Verification runs synchronously, so its state can be local to the thread.
var accepted {.threadvar.}: bool

proc recordVerdict(ok: cint, chain: StoreCtx): cint {.cdecl, gcsafe.} =
  accepted = ok != 0
  ok

proc allowUnknownIssuer(ok: cint, chain: StoreCtx): cint {.cdecl, gcsafe.} =
  # NoVerifyHost relaxes issuer trust, independently of peer identity.
  accepted = ok != 0 or X509_STORE_CTX_get_error(chain) in [
    X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT,
    X509_V_ERR_DEPTH_ZERO_SELF_SIGNED_CERT,
    X509_V_ERR_SELF_SIGNED_CERT_IN_CHAIN,
    X509_V_ERR_UNABLE_TO_GET_ISSUER_CERT_LOCALLY,
    X509_V_ERR_UNABLE_TO_VERIFY_LEAF_SIGNATURE]
  cint(accepted)

proc sigils_verify_chain*(chain: StoreCtx, arg: pointer): cint {.
    cdecl, gcsafe.} =
  ## Verify a chain, keeping LibreSSL's own verdict.
  ##
  ## When LibreSSL finds no trusted issuer, Apple's X509_verify_cert asks macOS
  ## to evaluate the chain and can return success. That ignores custom trust
  ## anchors and never checks the peer name, so any publicly trusted
  ## certificate sent without its issuer would pass for every host. LibreSSL
  ## reports its result to the verify callback before Apple's code runs.
  accepted = false
  result = X509_verify_cert(chain)
  if result == 1 and not accepted:
    X509_STORE_CTX_set_error(chain, X509_V_ERR_CERT_REJECTED)
    result = 0

proc sigils_verify*(ctx: Ctx, file, dir: cstring, custom, skip: cint): cint =
  SSL_CTX_set_cert_verify_callback(ctx, sigils_verify_chain, nil)
  if skip != 0:
    SSL_CTX_set_verify(ctx, SSL_VERIFY_PEER, allowUnknownIssuer)
    # The newer verifier skips its remaining checks without a trusted issuer.
    return X509_STORE_set_flags(SSL_CTX_get_cert_store(ctx),
      X509_V_FLAG_LEGACY_VERIFY)
  SSL_CTX_set_verify(ctx, SSL_VERIFY_PEER, recordVerdict)
  if custom != 0: 1.cint
  elif file != nil or dir != nil: SSL_CTX_load_verify_locations(ctx, file, dir)
  else: SSL_CTX_load_verify_locations(ctx, "/etc/ssl/cert.pem", nil)

proc sigils_alpn*(ctx: Ctx, protos: ptr byte, server: cint): cint =
  # The caller encodes [fail on mismatch, encoded size (2), ALPN list].
  if server != 0: return
  let
    encoded = cast[ptr UncheckedArray[byte]](protos)
    size = (cuint(encoded[1]) shl 8) or cuint(encoded[2])
  cint(SSL_CTX_set_alpn_protos(ctx, addr encoded[3], size) == 0)

proc sigils_selected*(ssl: Ssl, len: ptr cuint): cstring =
  SSL_get0_alpn_selected(ssl, addr result, len)

proc setPeer(ssl: Ssl, host: cstring, ip: cint): bool =
  SSL_set_hostflags(ssl, X509_CHECK_FLAG_NO_PARTIAL_WILDCARDS)
  let param = SSL_get0_param(ssl)
  if ip != 0:
    X509_VERIFY_PARAM_set1_ip_asc(param, host) == 1
  else:
    SSL_ctrl(ssl, SSL_CTRL_SET_TLSEXT_HOSTNAME, 0, host) == 1 and
      X509_VERIFY_PARAM_set1_host(param, host, 0) == 1

proc sigils_session*(ctx: Ctx, server: cint, host: cstring, ip: cint): Ssl =
  if server != 0: return
  let ssl = SSL_new(ctx)
  if ssl == nil: return
  let
    input = BIO_new(BIO_s_mem())
    output = BIO_new(BIO_s_mem())
  if input == nil or output == nil:
    discard BIO_free(input)
    discard BIO_free(output)
    SSL_free(ssl)
    return
  SSL_set_bio(ssl, input, output) # SSL_free owns both from here.
  SSL_set_connect_state(ssl)
  if host != nil and not setPeer(ssl, host, ip):
    SSL_free(ssl)
    return
  ssl

{.pop.}
