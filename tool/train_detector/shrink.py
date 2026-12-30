"""Writes <name>.int8.onnx: the exported model with the weights of its
MatMul/Gemm layers quantized to int8 (activations are quantized at run time),
about a third of the size. (onnxconverter_common's float16 conversion breaks
the backbone's Conv node, so there is no fp16 copy.)

    python shrink.py runs/small-640/export/rfdetr-small.onnx
"""

import sys
from pathlib import Path

from onnxruntime.quantization import QuantType, quantize_dynamic
from onnxruntime.quantization.shape_inference import quant_pre_process


def main() -> None:
    src = Path(sys.argv[1])

    prep = src.with_suffix(".prep.onnx")
    quant_pre_process(str(src), str(prep), skip_symbolic_shape=True)
    int8 = src.with_suffix(".int8.onnx")
    quantize_dynamic(str(prep), str(int8), weight_type=QuantType.QInt8,
                     op_types_to_quantize=["MatMul", "Gemm"])
    prep.unlink()

    for f in (src, int8):
        print(f"{f.name}: {f.stat().st_size / 1e6:.0f} MB")


if __name__ == "__main__":
    main()
