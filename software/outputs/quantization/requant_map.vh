// ====================================================
// AUTO-GENERATED FILE
// DO NOT EDIT BY HAND
// ====================================================
// Generated from:
// outputs/quantization/quant_scales.json
//
// Regenerate this file whenever the model is retrained
// or the quantization scales are changed.
//
// NOTE: SHIFT values are typically > 31.
// RTL needs a >= 6-bit shift amount and a 64-bit signed
// product (accumulator * M_FIXED) plus rounding constant.
// ====================================================
`ifndef REQUANT_MAP_VH
`define REQUANT_MAP_VH

// stem.conv
// M_FLOAT = 0.002374835217
// weight_scale = 0.002231010302
// input_scale = 0.016744005398
// output_scale = 0.015729953924
// output_scale_source = dw_sep_1.depthwise
`define REQUANT_M_STEM_CONV 32'sd1305579468
`define REQUANT_SHIFT_STEM_CONV 39

// dw_sep_1.depthwise
// M_FLOAT = 0.020876192327
// weight_scale = 0.038047741717
// input_scale = 0.015729953924
// output_scale = 0.028668505000
// output_scale_source = dw_sep_1.pointwise
`define REQUANT_M_DW_SEP_1_DEPTHWISE 32'sd1434601013
`define REQUANT_SHIFT_DW_SEP_1_DEPTHWISE 36

// dw_sep_1.pointwise
// M_FLOAT = 0.007072066933
// weight_scale = 0.006631371074
// input_scale = 0.028668505000
// output_scale = 0.026882027078
// output_scale_source = dw_sep_2.depthwise
`define REQUANT_M_DW_SEP_1_POINTWISE 32'sd1943954956
`define REQUANT_SHIFT_DW_SEP_1_POINTWISE 38

// dw_sep_2.depthwise
// M_FLOAT = 0.011026274971
// weight_scale = 0.010116778021
// input_scale = 0.026882027078
// output_scale = 0.024664676096
// output_scale_source = dw_sep_2.pointwise
`define REQUANT_M_DW_SEP_2_DEPTHWISE 32'sd1515439693
`define REQUANT_SHIFT_DW_SEP_2_DEPTHWISE 37

// dw_sep_2.pointwise
// M_FLOAT = 0.008794601716
// weight_scale = 0.005925267231
// input_scale = 0.024664676096
// output_scale = 0.016617557195
// output_scale_source = dw_sep_3.depthwise
`define REQUANT_M_DW_SEP_2_POINTWISE 32'sd1208720856
`define REQUANT_SHIFT_DW_SEP_2_POINTWISE 37

// dw_sep_3.depthwise
// M_FLOAT = 0.013479495088
// weight_scale = 0.017119621667
// input_scale = 0.016617557195
// output_scale = 0.021105114869
// output_scale_source = dw_sep_3.pointwise
`define REQUANT_M_DW_SEP_3_DEPTHWISE 32'sd1852607698
`define REQUANT_SHIFT_DW_SEP_3_DEPTHWISE 37

// dw_sep_3.pointwise
// M_FLOAT = 0.006643810034
// weight_scale = 0.003149885596
// input_scale = 0.021105114869
// output_scale = 0.010006110499
// output_scale_source = dw_sep_4.depthwise
`define REQUANT_M_DW_SEP_3_POINTWISE 32'sd1826236596
`define REQUANT_SHIFT_DW_SEP_3_POINTWISE 38

// dw_sep_4.depthwise
// M_FLOAT = 0.004826397538
// weight_scale = 0.008100454263
// input_scale = 0.010006110499
// output_scale = 0.016793900587
// output_scale_source = dw_sep_4.pointwise
`define REQUANT_M_DW_SEP_4_DEPTHWISE 32'sd1326670053
`define REQUANT_SHIFT_DW_SEP_4_DEPTHWISE 38

// dw_sep_4.pointwise
// M_FLOAT = 0.005282289046
// weight_scale = 0.003176371648
// input_scale = 0.016793900587
// output_scale = 0.010098589687
// output_scale_source = dw_sep_5.depthwise
`define REQUANT_M_DW_SEP_4_POINTWISE 32'sd1451984557
`define REQUANT_SHIFT_DW_SEP_4_POINTWISE 38

// dw_sep_5.depthwise
// M_FLOAT = 0.010421531706
// weight_scale = 0.013688192593
// input_scale = 0.010098589687
// output_scale = 0.013264023413
// output_scale_source = dw_sep_5.pointwise
`define REQUANT_M_DW_SEP_5_DEPTHWISE 32'sd1432324411
`define REQUANT_SHIFT_DW_SEP_5_DEPTHWISE 37

// dw_sep_5.pointwise
// M_FLOAT = 0.004563307752
// weight_scale = 0.002739636447
// input_scale = 0.013264023413
// output_scale = 0.007963215272
// output_scale_source = dw_sep_6.depthwise
`define REQUANT_M_DW_SEP_5_POINTWISE 32'sd1254352484
`define REQUANT_SHIFT_DW_SEP_5_POINTWISE 38

// dw_sep_6.depthwise
// M_FLOAT = 0.009471306029
// weight_scale = 0.017485323853
// input_scale = 0.007963215272
// output_scale = 0.014701182448
// output_scale_source = dw_sep_6.pointwise
`define REQUANT_M_DW_SEP_6_DEPTHWISE 32'sd1301726389
`define REQUANT_SHIFT_DW_SEP_6_DEPTHWISE 37

// dw_sep_6.pointwise
// M_FLOAT = 0.003573241330
// weight_scale = 0.002671578503
// input_scale = 0.014701182448
// output_scale = 0.010991522646
// output_scale_source = dw_sep_7.depthwise
`define REQUANT_M_DW_SEP_6_POINTWISE 32'sd1964410195
`define REQUANT_SHIFT_DW_SEP_6_POINTWISE 39

// dw_sep_7.depthwise
// M_FLOAT = 0.010972571900
// weight_scale = 0.020877477691
// input_scale = 0.010991522646
// output_scale = 0.020913535216
// output_scale_source = dw_sep_7.pointwise
`define REQUANT_M_DW_SEP_7_DEPTHWISE 32'sd1508058799
`define REQUANT_SHIFT_DW_SEP_7_DEPTHWISE 37

// dw_sep_7.pointwise
// M_FLOAT = 0.004716627085
// weight_scale = 0.013249753967
// input_scale = 0.020913535216
// output_scale = 0.058749439209
// output_scale_source = fc
`define REQUANT_M_DW_SEP_7_POINTWISE 32'sd1296496581
`define REQUANT_SHIFT_DW_SEP_7_POINTWISE 38

// fc: final FC layer: argmax raw INT32 accumulators; no requantization

`endif // REQUANT_MAP_VH
