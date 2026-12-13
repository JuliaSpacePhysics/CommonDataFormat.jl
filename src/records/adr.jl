"""
Attribute Descriptor Record (ADR)

Contains a description of an attribute in a CDF. There will be one ADR per attribute. The ADRhead field of the ADR contains the file offset of the first ADR.
"""
struct ADR{RS} <: Record
    # header::Header
    ADRnext::RS    # Offset to next ADR in chain
    AgrEDRhead::RS    # The offset of the first Attribute g/rEntry Descriptor Record (AgrEDR) for this attribute.
    Scope::Int32     # 1 = global, 2 = variable
    Num::Int32          # Attribute number
    NgrEntries::Int32      # Number of g/rEntries
    MAXgrEntry::Int32     # Highest g/rEntry number
    rfuA::RInt32        # Reserved field A
    AzEDRhead::RS   # The offset of the first Attribute zEntry Descriptor Record (AzEDR) for this attribute.
    NzEntries::Int32      # Number of zEntries
    MAXzEntry::Int32     # Highest zEntry number
    rfuE::RInt32        # Reserved field E
    name_pos::Int       # Name is read on demand (`adr_name`); lookups only compare it in place
end

is_global(adr) = adr.Scope == 1
# Scope, read without parsing the rest of the ADR: header + ADRnext + AgrEDRhead
is_global(buf::CDFBuffer{RS}, offset) where {RS} = read_be(buf.bytes, offset + 3 * sizeof(RS) + 5, Int32) == 1
_adr_name_pos(::CDFBuffer{RS}, offset) where {RS} = offset + 37 + 4 * sizeof(RS)


@inline function ADR(buf::CDFBuffer{RS}, offset) where {RS}
    pos = check_record_type(4, buf, offset)
    # Read ADR fields
    fields, pos = read_be_fields(buf.bytes, pos, ADR{RS}, Val(1:11))
    return ADR{RS}(fields..., pos)
end

adr_name(buf::CDFBuffer, adr::ADR) = readname(buf, adr.name_pos)
