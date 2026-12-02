# Transcript processing and provider consent

The product model accepts text the user selects and an explicit summary or study-guide operation. It prepares a bounded payload containing only the selected text, the operation and the payload schema. A local processor can obtain the payload without network consent. A future remote adapter requires an explicit confirmation for the selected request and HTTPS endpoint. The receipt is held in memory, expires after five minutes and can be consumed once. Editing the selection or switching the provider or destination requires a fresh confirmation.

The provider chooser should show the destination and a preview of the text before the user confirms. Use a local option when eligible and keep remote processing off by default. A remote adapter must refuse redirects, bound response size and duration, and leave retry to a fresh user confirmation. Contract and response validation must run on owned samples before enabling a provider. Provider responses, request text and credentials are outside diagnostic exports.

## Credential storage design

- Use a Keychain generic-password item for each remote provider, scoped by the service `com.alzm10.ytnext.transcript-provider.v1` and the provider's UUID as the account. Store a persistent identifier and endpoint in ordinary settings. Store the token solely in the Keychain item's value.
- Use `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` and keep synchronizable storage disabled. Read only the selected provider's exact item after confirmation. Delete the item when the user disconnects the provider.
- Verify the app's authorized signing and its Keychain access entitlement before enabling writes. Request an access group only when supported by the approved deployment. Surface Keychain failures instead of saving credentials in preferences or a backup.
- Build authorization headers only in the remote adapter and redact request and response details from failures. Keep credential data out of configurable URLs, JSON payloads, logs, diagnostics, backup and exports.

This stage provides the payload and consent model and an owned offline fixture. Transport, the Keychain adapter, in-app confirmation and host transcript access require separate integration and device reviews.

[Apple Keychain accessibility guidance](https://developer.apple.com/documentation/security/restricting-keychain-item-accessibility)
