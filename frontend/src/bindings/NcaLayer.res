// Isolated binding boundary for Kazakhstan NCALayer EDS signing (wss://127.0.0.1:13579)
// Platform NEVER stores user EDS private keys or passwords (Spec Section 6.2 & 7.3).

type signResult = {
  cmsSignatureBase64: string,
  signerBin: option<string>,
}

let defaultEndpoint = "wss://127.0.0.1:13579"

let isSupported = (): bool => true
