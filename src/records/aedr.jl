# An Attribute Entry Descriptor Record (AEDR) contains a description of an attribute entry. There are two types of AEDRs: AgrEDRs describing g/rEntries and AzEDRs describing zEntries. The AgrEDRhead field of an ADR contains the file offset of the first AgrEDR for the corresponding attribute. Likewise, the AzEDRhead field of an ADR contains the file offset of the first AzEDR. The linked lists of AEDRs starting at AgrEDRhead and AzEDRhead will contain only AEDRs of that type - AgrEDRs or AzEDRs, respectively. Note that the term g/rEntry is used to refer to an entry that may be either a gEntry or an rEntry. The type of entry described by an AgrEDR depends on the scope of the corresponding attribute. AgrEDRs of a global-scoped attribute describe gEntries. AgrEDRs of a variable-scoped attribute describe rEntries. The scope of an attribute is stored in the Scope field of the corresponding ADR.

"""
    AEDR

Attribute g/r Entry Descriptor Record.
Describes a global entry (for global attributes) or rVariable entry (for variable attributes).
"""
struct AEDR{RS, A}
    # header::Header
    AEDRnext::RS     # Offset to next AEDR in chain
    AttrNum::Int32      # Attribute number
    CDFDataType::Int32     # CDF data type of the entry
    Num::Int32          # Entry number
    NumElems::Int32     # Number of elements in the entry
    NumStrings::Int32   # Number of strings (for string data)
    rfuB::RInt32         # Reserved field B
    rfuC::RInt32         # Reserved field C
    rfuD::RInt32         # Reserved field D
    rfuE::RInt32         # Reserved field E
    Value::A            # This consists of the number of elements (specified by the NumElems field) of the data type (specified by the DataType field). This can be thought of as a 1-dimensional array of values (stored contiguously). The size of this field is the product of the number of elements and the size in bytes of each element.
end

aedr_num(buf::CDFBuffer{RS}, offset) where {RS} =
    read_be(buf.bytes, offset + 13 + 2 * sizeof(RS), Int32)

# (data type, number of elements, position of the value)
function aedr_value(buf::CDFBuffer{RS}, offset) where {RS}
    base = offset + 2 * sizeof(RS)
    return read_be(buf.bytes, base + 9, Int32), read_be(buf.bytes, base + 17, Int32), base + 41
end

function load_aedr_data(buf::CDFBuffer, offset, needs_byte_swap)
    datatype, NumElems, pos = aedr_value(buf, offset)
    return with_eltype(datatype) do T
        T === String ? load_char_data(buf.bytes, pos, NumElems) :
            load_attribute_data(T, buf.bytes, pos, NumElems, needs_byte_swap)
    end
end


function load_attribute_data(::Type{T}, buffer::Vector{UInt8}, pos, NumElems, needs_byte_swap) where {T}
    checkbounds(buffer, pos:(pos + NumElems * sizeof(T) - 1))
    data = Vector{T}(undef, NumElems)
    unit = needs_byte_swap ? _swap_unit(T) : 1
    GC.@preserve data buffer _byte_swap!(Ptr{UInt8}(_ptr(data)), pointer(buffer, pos), NumElems * sizeof(T), unit)
    return data
end

function load_char_data(buffer::Vector{UInt8}, pos, NumElems)
    checkbounds(buffer, pos:(pos + NumElems - 1))
    return _utf8(GC.@preserve buffer unsafe_string(pointer(buffer, pos), NumElems))
end
