## OpenSSL TLS streams on Unix and upstream BearSSL streams on Windows.
when defined(windows):
  include ./tlsstream_bearssl
else:
  import ./openssl/tlsstream as opensslTlsStream
  export opensslTlsStream
