# Private signed simulation PDF and QR check

In the debug app, open **My Contracts** and complete simulation consent and signing for both synthetic accounts. Select **Save signed simulation PDF**. The backend renders the frozen English and Arabic terms and includes both simulated signing timestamps. The mobile save dialog opens with the authorized download. For older versions, either participant may save an existing issued PDF from the version history.

Issuance requires both matching signatures and the latest frozen review. It binds the file to the selected agreement version. Concurrent requests use the same document reference and the first persisted PDF bytes. A revision can block pending issuance, while participants retain access to previously issued copies. Downloads require a participant session and send no-store responses.

The QR opens the simulation verifier on the computer running the local stack on port 3000. The verifier exposes the issued PDF digest. It computes the hash of a selected local PDF in the browser and compares the hashes without sending the file. The PDF's visual pages use the repository's Arabic font and are rasterized for this demo.

The API uses the same local feature gate as simulated signing. Its signature and document records are independent of live agreement status. Use synthetic data from the disposable backend. [Sharp text rendering](https://sharp.pixelplumbing.com/api-constructor/) · [Mobile save dialog](https://pub.dev/packages/flutter_file_dialog/versions/3.0.3)
