/// The public half of the key that signs btw's disk images: a raw Ed25519 key
/// in base64. The private half is only in the GitHub Actions secret
/// BTW_SIGNING_KEY, never in this repo; the README says how to make the pair.
///
/// Until it's replaced, the app doesn't download images, and
/// scripts/sign-image.sh stops a release from being published.
let releasePublicKey = "REPLACE-WITH-YOUR-PUBLIC-KEY"
