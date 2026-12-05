# Transcript processing and provider consent

The transcript browser has two study paths. Study Excerpts, Study Cards and Find Caption Evidence use local deterministic processing. AI Intelligence can send an explicitly approved excerpt to OpenAI and show model-generated summaries, questions, learning material and other task results.

## OpenAI transport

- The preview shows the exact JSON excerpt, task, model and `https://api.openai.com/v1/responses`. It includes no host, video or account identifier added by the app. Each request uses a single-use confirmation.
- The provider uses GPT-5 mini, a fixed HTTPS destination, structured output, no tools, and `store: false`. OpenAI API data handling and billing still apply.
- The credential is entered into a secure field for each send, held for the request and kept out of persistent storage. This is an owner-controlled development preview with a user-supplied restricted key. Public deployment needs a separate credential and distribution review. OpenAI recommends a server boundary for deployed clients.
- Each request covers at most 120 caption lines and about 24 KiB of cue data. The transport permits one in flight, up to 12 attempts per app process, a 45-second resource deadline, 1,800 output tokens and a 128 KiB response ceiling. Rate-limit responses trigger a cooldown. Retry requires another send.
- A cited cue is resolved against the immutable source map. The UI displays its original timestamp and quote, and validates current-video identity at seek and save time. A valid cue reference still requires human judgment about whether the quote supports the claim.
- Cancellation stops the local task. A request already received by the service may still be billed. Diagnostics and ordinary backups receive neither the credential nor the remote payload.

[Responses API](https://platform.openai.com/docs/api-reference/responses/create) · [Structured outputs](https://developers.openai.com/api/docs/guides/structured-outputs) · [OpenAI data controls](https://developers.openai.com/api/docs/guides/your-data) · [API key guidance](https://help.openai.com/en/articles/5112595-best-practices-for-api-key-safety)

## Apple Foundation Models

The separate iOS 26 Swift bridge uses Apple’s on-device `SystemLanguageModel`, reports the eligibility and readiness states and produces source cue IDs through guided generation. It does not change the product’s Theos dependencies or minimum deployment target. The pinned Xcode workflow checks its arm64 link and Objective-C entry class. Runtime execution, suitable language support and packaging in the authorized host require hardware validation before integration.

[Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel) · [Guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation)


The OpenAI screen offers a session request limit of 1, 3, 6 or 12 requests. The default is 12. The preview shows how many requests remain and the maximum output-token count before consent. Changing the limit preserves the number already submitted. A cancellation after submission can still be billed. The app holds the limit and count only for the current process.


Compare from an open saved transcript to match a phrase against two local records. Each section shows how many cues match and the source timestamps for those cues. This comparison runs on the device and uses the existing caption and copy paths.
