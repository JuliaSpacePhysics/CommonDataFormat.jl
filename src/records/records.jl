# CDF Record structures and definitions
# Based on the C++ CDFpp implementation structure
# [CDF Internal Format Description](https://spdf.gsfc.nasa.gov/pub/software/cdf/doc/cdfifd.pdf)
Base.iterate(r::Record, i = 1) = i > fieldcount(typeof(r)) ? nothing : (getfield(r, i), i + 1)

# Every record starts with its size (RS) then its type (Int32). The ADR, AEDR and
# VDR chains all store the next record's offset in the field right after that header.
record_size(buf::CDFBuffer{RS}, offset) where {RS} = Int(read_be(buf.bytes, offset + 1, RS))
get_record_type(buf::CDFBuffer{RS}, offset) where {RS} = read_be(buf.bytes, offset + sizeof(RS) + 1, Int32)
_after_header(::CDFBuffer{RS}, offset) where {RS} = offset + sizeof(RS) + 5
next_record_offset(buf::CDFBuffer{RS}, offset) where {RS} = Int(read_be(buf.bytes, _after_header(buf, offset), RS))

@inline function check_record_type(record_type::Integer, buf::CDFBuffer, offset)
    @assert get_record_type(buf, offset) == record_type
    return _after_header(buf, offset)
end

include("cdr.jl")
include("gdr.jl")
include("vdr.jl")
include("vxr.jl")
include("adr.jl")
include("aedr.jl")
include("cpr.jl")
include("ccr.jl")
include("cvvr.jl")

"""
    decode_cdr_flags(flags::UInt32)

Decode the CDR flags field into individual boolean flags.

# CDF Flags (from CDF specification):
- Bit 0: Majority (1=row-major, 0=column-major)
- Bit 1: File format (1=single-file, 0=multi-file)
- Bit 2: Checksum used (1=checksum present, 0=no checksum)
- Bit 3: MD5 checksum method (requires bit 2=1)
"""
function decode_cdr_flags(flags)
    flags = UInt32(flags)
    return (
        single_file_format = (flags & 0x02) != 0,
        checksum_used = (flags & 0x04) != 0,
        md5_checksum = (flags & 0x08) != 0,
    )
end

function Base.show(io::IO, cdr::CDR)
    flag_info = decode_cdr_flags(cdr.flags)

    println(io, "CDR (CDF Descriptor Record):")
    println(io, "  Version: $(cdr.version).$(cdr.release).$(cdr.increment)")
    println(io, "  Encoding: $(cdr.encoding)")
    println(io, "  Flags: 0x$(string(cdr.flags, base = 16, pad = 8))")
    println(io, "    - Majority: $(majority(cdr))")
    println(io, "    - Single File Format: $(flag_info.single_file_format)")
    println(io, "    - Checksum Used: $(flag_info.checksum_used)")
    println(io, "    - MD5 Checksum: $(flag_info.md5_checksum)")
    println(io, "  Identifier: $(cdr.identifier)")
    return
end
