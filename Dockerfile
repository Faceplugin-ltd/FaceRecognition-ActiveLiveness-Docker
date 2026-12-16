# Face-Recognition-LivenessDetection-Demo-Linux
# Native libs are linux/amd64 and need glibc 2.38+ (Debian Trixie).
FROM --platform=linux/amd64 python:3.12-slim-trixie

RUN apt-get update -y && apt-get install -y --no-install-recommends \
        psmisc curl util-linux e2fsprogs libgomp1 libuuid1 zlib1g libusb-0.1-4 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /root/facesdk

COPY requirements.txt .
RUN pip3 install --no-cache-dir -r requirements.txt
# Exercise the default HTTPS certificate path before publishing the image.
RUN python -c "from werkzeug.serving import generate_adhoc_ssl_context; generate_adhoc_ssl_context()"

COPY app.py sdk.py http_body.py license_ux.py \
     liveness_session.py video_analysis.py ./
COPY demo ./demo/
COPY libs ./libs/

ENV LICENSE=/root/facesdk/license.txt
ENV LD_LIBRARY_PATH=/root/facesdk/libs/cpu
ENV PORT=8094
ENV FACESDK_BIND_HOST=0.0.0.0
ENV FACESDK_HTTPS=1

RUN test -f ./libs/cpu/libFaceRecognitionSDK.so \
    && test -f ./libs/cpu/libFaceLivenessSDK.so \
    && test -f ./libs/cpu/libonnxruntime.so.1 \
    && test -f ./libs/cpu/libonnxruntime_providers_shared.so \
    && test -f ./libs/cpu/fpmodels/det.fpx \
    && test -f ./libs/cpu/fpmodels/lmk.fpx \
    && test -f ./libs/cpu/fpmodels/attr.fpx \
    && test -f ./libs/cpu/fpmodels/recog.fpx \
    && test -f ./libs/cpu/fpmodels/live.fpx \
    && test -f ./libs/cpu/fpmodels/deepfake.fpx

CMD ["python3", "app.py"]
EXPOSE 8094
