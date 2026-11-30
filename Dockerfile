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
     liveness_session.py video_analysis.py run.sh ./
COPY demo ./demo/
COPY libs ./libs/

ENV LICENSE=/root/facesdk/license.txt
ENV LD_LIBRARY_PATH=/root/facesdk/libs/recognition/cpu:/root/facesdk/libs/liveness/cpu
ENV PORT=8094
ENV FACESDK_BIND_HOST=0.0.0.0
ENV FACESDK_HTTPS=1

RUN chmod +x ./run.sh \
    && test -f ./libs/recognition/cpu/libFaceRecognitionSDK.so \
    && test -f ./libs/recognition/cpu/libfacerec.so \
    && test -f ./libs/recognition/cpu/far.fpk \
    && (test -f ./libs/recognition/cpu/libonnxruntime.so || test -f ./libs/recognition/cpu/libonnxruntime.so.1) \
    && test -f ./libs/liveness/cpu/libFaceLivenessSDK.so \
    && test -f ./libs/liveness/cpu/libfacerec.so \
    && test -f ./libs/liveness/cpu/fal.fpk \
    && (test -f ./libs/liveness/cpu/libonnxruntime.so || test -f ./libs/liveness/cpu/libonnxruntime.so.1)

CMD ["./run.sh"]
EXPOSE 8094
