kernel void downLight(device const float *src [[buffer(0)]],device const float *key [[buffer(1)]],device const float *light [[buffer(2)]],device float *dst [[buffer(3)]],constant Job& q [[buffer(4)]],uint2 xy [[thread_position_in_grid]]){
 reduceLight(src,key,light,dst,q,xy.x,xy.y);
}
kernel void blurLight(device const float *src [[buffer(0)]],device float *dst [[buffer(1)]],constant Job& q [[buffer(2)]],constant int& axis [[buffer(3)]],uint2 xy [[thread_position_in_grid]]){
 boxLight(src,dst,q,xy.x,xy.y,axis);
}
kernel void upLight(device const float *src [[buffer(0)]],device const float *hk [[buffer(1)]],device float *dst [[buffer(2)]],device float *fine [[buffer(3)]],constant Job& q [[buffer(4)]],uint2 xy [[thread_position_in_grid]]){
 expandLight(src,hk,dst,fine,q,xy.x,xy.y);
}
