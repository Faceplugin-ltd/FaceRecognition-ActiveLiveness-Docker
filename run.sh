#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

REC="$(pwd)/libs/recognition/cpu"
LIV="$(pwd)/libs/liveness/cpu"
LIB_DRIVE="https://drive.google.com/drive/folders/17TTpOkkc2ECrOsYP04RZnnUuIPhAhwJo?usp=sharing"

# Inside Docker, a plain `docker run` has the container's own /etc/machine-id. The
# license is then bound to that id, not the host, and will not match later.
require_docker_launch() {
  [[ -f /.dockerenv ]] || return 0
  local ok=1 shm_kb
  mountpoint -q /etc/machine-id || ok=0
  shm_kb="$(df -k /dev/shm | awk 'NR==2 {print $2}')"
  [[ "${shm_kb:-0}" -ge 1900000 ]] || ok=0
  # Privileged sets CAP_SYS_ADMIN. A normal docker run does not.
  python3 -c 'import pathlib; c=int(pathlib.Path("/proc/1/status").read_text().split("CapEff:")[1].split()[0], 16); raise SystemExit(0 if c & (1 << 21) else 1)' || ok=0
  [[ "$ok" -eq 1 ]] && return 0
  echo "ERROR: Do not start this image with a plain docker run." >&2
  echo "That uses the container's own machine id, so the license machine code is wrong." >&2
  echo >&2
  echo "docker run -d --name faceplugin-face-recognition-liveness \\" >&2
  echo "  --shm-size=2gb --privileged \\" >&2
  echo "  -p 8094:8094 \\" >&2
  echo "  -v /etc/machine-id:/etc/machine-id:ro \\" >&2
  echo "  faceplugin/face-recognition-liveness-demo:latest" >&2
  exit 1
}

require_docker_launch

# Standard ships libonnxruntime.so as a real file; Plus ships that name as a link to
# libonnxruntime.so.1. -f follows the link, so a dangling link still fails here.
check_onnx() {
  local dir="$1"
  [[ -f "$dir/libonnxruntime.so" || -f "$dir/libonnxruntime.so.1" ]]
}

fail_lib() {
  echo "ERROR: ./$1 is incomplete."
  echo "Need: $2"
  echo "Download all files from Google Drive into ./$1/:"
  echo "  $LIB_DRIVE"
  exit 1
}

[[ -f "$REC/libFaceRecognitionSDK.so" && -f "$REC/libfacerec.so" && -f "$REC/far.fpk" ]] \
  && check_onnx "$REC" \
  || fail_lib "libs/recognition/cpu" "libFaceRecognitionSDK.so, libfacerec.so, far.fpk, libonnxruntime.so"

[[ -f "$LIV/libFaceLivenessSDK.so" && -f "$LIV/libfacerec.so" && -f "$LIV/fal.fpk" ]] \
  && check_onnx "$LIV" \
  || fail_lib "libs/liveness/cpu" "libFaceLivenessSDK.so, libfacerec.so, fal.fpk, libonnxruntime.so"

for d in "$REC" "$LIV"; do
  if [[ ! -e "$d/libonnxruntime.so" && -f "$d/libonnxruntime.so.1" ]]; then
    ln -s libonnxruntime.so.1 "$d/libonnxruntime.so"
  fi
done

# Both SDKs ship some libraries under the same soname. The dynamic linker resolves a
# dependency by soname against what is already loaded, so the first directory on
# LD_LIBRARY_PATH supplies BOTH SDKs. If they were built against different versions of
# those libraries, one will misbehave. Report the overlap rather than let it surprise
# someone later; see the note at the top of sdk.py.
overlap="$(comm -12 \
  <(cd "$REC" && ls *.so* 2>/dev/null | sort) \
  <(cd "$LIV" && ls *.so* 2>/dev/null | sort) | tr '\n' ' ')"
if [[ -n "${overlap// /}" ]]; then
  echo "NOTE: both SDKs ship: ${overlap}"
  echo "      The recognition copy is used for both (it is first on LD_LIBRARY_PATH)."
  echo "      If liveness fails to initialise, run the two SDKs in separate processes."
fi

export LICENSE="${LICENSE:-$(pwd)/license.txt}"
# Must be exported before python starts: the linker reads it at process start, so
# setting it from Python would be too late for dlopen's dependency resolution.
export LD_LIBRARY_PATH="$REC:$LIV${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PORT="${PORT:-${FACESDK_PORT:-8094}}"
export FACESDK_BIND_HOST="${FACESDK_BIND_HOST:-0.0.0.0}"
export FACESDK_HTTPS="${FACESDK_HTTPS:-1}"

echo "Starting Face Recognition + Liveness demo on port $PORT ..."
if [[ "$FACESDK_HTTPS" == "0" ]]; then
  echo "Open http://127.0.0.1:$PORT/ when it is ready."
  echo "Remote browsers need HTTPS before they can use the camera."
else
  echo "Open https://localhost:$PORT/ on this machine,"
  echo "or https://<this-machine-ip>:$PORT/ from another device."
  echo "Accept the browser certificate warning the first time."
fi
exec python3 app.py
