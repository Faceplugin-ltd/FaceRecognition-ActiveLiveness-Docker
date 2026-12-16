# Native runtime

Both SDKs and every model live in one folder. Recognition and liveness are not
separate trees.

```text
libs/cpu/
    libFaceRecognitionSDK.so
    libFaceLivenessSDK.so
    libonnxruntime.so.1
    libonnxruntime_providers_shared.so
    fpmodels/det.fpx
    fpmodels/lmk.fpx
    fpmodels/attr.fpx
    fpmodels/recog.fpx
    fpmodels/live.fpx
    fpmodels/deepfake.fpx
```

`python3 app.py` restarts once so the dynamic linker sees `libs/cpu`, then loads
each SDK by its own file name. The two libraries still export the same symbol
names, so each is opened with `RTLD_LOCAL`.

The binaries are not in git. Download them from the release for your platform and
unpack into `libs/cpu/`.
