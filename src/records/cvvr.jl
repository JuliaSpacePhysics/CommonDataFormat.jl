struct CVVR <: Record
    cSize::Int64
    data_offset::Int
end

@inline function CVVR(buf::CDFBuffer{RS}, offset) where {RS}
    cSize, pos = read_be_i(buf.bytes, _after_header(buf, offset) + sizeof(Int32), RS)
    return CVVR(Int64(cSize), pos)
end

function load_cvvr_data!(dest::Ptr{UInt8}, buf::CDFBuffer, offset, n, compression::CompressionType)
    cvvr = CVVR(buf, offset)
    decompress_bytes!(dest, buf.bytes, cvvr.data_offset, n, cvvr.cSize, compression)
    return
end

# Whole gzip CVVRs, given as `(dest, offset, nbytes)`, decoded in lockstep.
function load_cvvr_group!(buf::CDFBuffer, jobs::NTuple{N,Tuple{Ptr{UInt8},Int,Int}}) where {N}
    src = buf.bytes
    members = map(jobs) do (dest, offset, n)
        c = CVVR(buf, offset)
        checkbounds(src, c.data_offset:(c.data_offset + c.cSize - 1))
        (dest, n, pointer(src, c.data_offset), Int(c.cSize))
    end
    GC.@preserve src gzip_decompress!(members)
    return
end
