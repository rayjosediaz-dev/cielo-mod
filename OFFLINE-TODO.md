# Offline experimental
This branch removes the HTTP replacement path from the iOS UI. LocalUnityHeader reads and validates only the UnityFS header. It does not edit textures. No output is produced. Main remains unchanged.
Remaining work:
- Implement block info and block decoding (LZ4/LZ4HC and other supported codecs), directory bounds and serialized file parsing.
- Evaluate AssetsTools.NET with .NET iOS AOT or a native implementation; verify dependencies and licensing. No AssetsTools.NET integration currently exists.
- Enumerate Texture2D and Cubemap assets, identify sky resources, preserve unrelated resources.
- Implement supported texture encoders, dimensions, mipmaps, streamed resources and metadata; reject unsupported formats explicitly.
- Rebuild UnityFS, reopen and verify changed texture pixels and unchanged unrelated assets. Preserve original filename and never overwrite input.
- Connect verified output to ShareLink, add progress and cancellation, test memory usage and airplane mode on iPhone.
- Compile and test against an authorized original map fixture. Do not mark success before actual output verification.
