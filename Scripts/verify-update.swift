import CryptoKit
import Foundation

let args = CommandLine.arguments
guard args.count == 4, let key = Data(base64Encoded: args[1]), let signature = Data(base64Encoded: args[2])
else { exit(2) }
let archive = try Data(contentsOf: URL(fileURLWithPath: args[3]), options: .mappedIfSafe)
let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: key)
guard publicKey.isValidSignature(signature, for: archive) else {
    FileHandle.standardError.write(Data("Installer signature does not match the app's public key.\n".utf8))
    exit(1)
}
