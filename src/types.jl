abstract type Record end

abstract type ReservedField end
struct RInt32 <: ReservedField end

_sizeof(x) = sizeof(x)
_sizeof(::Type{RInt32}) = sizeof(Int32)

# The magic number determines the width of record sizes and file offsets,
# including those needed to decompress the file before a dataset exists.
struct CDFBuffer{RS}
    bytes::Vector{UInt8}
end

struct OffsetsIterator{RS}
    buffer::CDFBuffer{RS}
    start_pos::Int
end

OffsetsIterator(buf::CDFBuffer, head::Integer) = OffsetsIterator(buf, Int(head))

Base.eltype(::Type{<:OffsetsIterator}) = Int
# O(n) walk, but cheaper than reallocation `map` would do growing unsized
Base.length(iter::OffsetsIterator) = count(Returns(true), iter)

function Base.iterate(iter::OffsetsIterator, pos::Int = iter.start_pos)
    pos == 0 && return nothing
    return (pos, next_record_offset(iter.buffer, pos))
end
