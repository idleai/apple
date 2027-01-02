# Additional license texts

The build reads licenses directly from the pinned dependencies when available.
These upstream copies cover crates that omit license files and libraries included in generated or bundled code.

- [boltffi](https://raw.githubusercontent.com/boltffi/boltffi/2006d8f742e29a1b023fe92532fcadf678d6e399/LICENSE)
- [facet](https://raw.githubusercontent.com/facet-rs/facet/0aeb286651f6e1c867f32731fc2ab23971bf3d0f/LICENSE-MIT)
- [facet_generate](https://raw.githubusercontent.com/redbadger/facet-generate/d1505af45daf8036050e1eb5ec776f3ec1e52630/LICENSE)
- [jsonschema](https://raw.githubusercontent.com/Stranger6667/jsonschema/e9dbe5ffd558f503f4444b8e86bb595dbcfc8cfb/LICENSE)
- [libyaml](https://raw.githubusercontent.com/yaml/libyaml/0.2.5/License)
- [mutants](https://raw.githubusercontent.com/sourcefrog/cargo-mutants/9685de346012afb9c379432eaf9c6960e22185df/LICENSE)
- [rustc_lexer](https://raw.githubusercontent.com/rust-lang/rust/060fe88610ff8bad0e687a819bcb705fe988412a/LICENSE-MIT)
- [serde-runtime](https://raw.githubusercontent.com/novifinancial/serde-reflection/e5cd3c3b3f3acf908a06c39ff36868ead18958ce/LICENSE-APACHE)
- [simd](https://raw.githubusercontent.com/Nugine/simd/d74c030d9dc4f3cae02146d1f497ff62726ef09a/LICENSE)

The [Yams 6.4.1 license](https://github.com/jpsim/Yams/blob/6.4.1/LICENSE) is copied here so notice generation works with Xcode and SwiftPM checkout layouts. Update it when changing the Yams pin.

The [MSAL 2.19.2 MIT notice](https://github.com/AzureAD/microsoft-authentication-library-for-objc/blob/2.19.2/MSAL/src/public/MSALPublicClientApplication.h) ships with the pinned macOS SDK. Update it with the project and workspace pins.

The Apache 2.0 text comes from the pinned Microsoft vscode-russh checkout. It covers the Apache-licensed SSH packages, the Apache option for yasna and [OpenSSL 3](https://github.com/openssl/openssl/blob/openssl-3.5/LICENSE.txt).

The [objc2 workspace notice](https://github.com/madsmtm/objc2/blob/b4167b582b2f75f9a1be75495c41b765344fd03c/LICENSE.md)
covers block2, objc2, objc2-encode, objc2-core-foundation and objc2-foundation.
Their pinned revisions share the same upstream notice. The copy includes
the [MIT terms](https://spdx.org/licenses/MIT.html) referenced by the project.
