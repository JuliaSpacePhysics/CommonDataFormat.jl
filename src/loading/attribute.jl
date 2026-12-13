# One AEDR entry: a CDF_CHAR/UCHAR string or a numeric vector.
const AttribEntry = Union{String, Vector}
const GlobalAttribValue = Union{Vector{String}, Vector{AttribEntry}}

function _ordered_offsets(buf::CDFBuffer, head)
    offs = collect(OffsetsIterator(buf, head))
    if length(offs) > 1
        num(o) = aedr_num(buf, o)
        issorted(offs; by = num) || sort!(offs; by = num)
    end
    return offs
end

function _load_aedr_char(buf::CDFBuffer, offset)
    _, n, pos = aedr_value(buf, offset)
    return load_char_data(buf.bytes, pos, n)
end

# Load all attribute entries for a given attribute from its AEDRs: rEntries, then zEntries.
# Writers may chain AEDRs out of entry-number order, so each chain is ordered by entry number.
function load_attribute_entries(buf::CDFBuffer, adr, needs_byte_swap)
    offs = if adr.AzEDRhead == 0
        _ordered_offsets(buf, adr.AgrEDRhead)
    elseif adr.AgrEDRhead == 0
        _ordered_offsets(buf, adr.AzEDRhead)
    else
        append!(
            _ordered_offsets(buf, adr.AgrEDRhead),
            _ordered_offsets(buf, adr.AzEDRhead),
        )
    end
    is_char(o) = (dt = first(aedr_value(buf, o)); dt == CDF_CHAR || dt == CDF_UCHAR)
    if all(is_char, offs)
        return String[_load_aedr_char(buf, o) for o in offs]
    end
    return AttribEntry[load_aedr_data(buf, o, needs_byte_swap) for o in offs]
end

"""
    attrib(cdf::CDFDataset)

Global attributes, each read on access.
"""
attrib(cdf::CDFDataset) = LazyAttrib(cdf)
attrib(cdf::CDFDataset, name::String) = attrib(cdf)[name]

# Lazy dict-like view of the global attributes (`varnum === nothing`) or of variable `varnum`'s.
# r- and z-variables are numbered independently, so `zvar` selects the entry chain `varnum` indexes.
struct LazyAttrib{CDF, N, V} <: AbstractDict{String, V}
    cdf::CDF
    varnum::N
    zvar::Bool
end

LazyAttrib(cdf) = LazyAttrib{typeof(cdf), Nothing, GlobalAttribValue}(cdf, nothing, false)
LazyAttrib(cdf, varnum::Integer, zvar::Bool) = LazyAttrib{typeof(cdf), typeof(varnum), AttribEntry}(cdf, varnum, zvar)

@inline _in_scope(la::LazyAttrib, buf, offset) = is_global(buf, offset) == isnothing(la.varnum)

# Offset of variable `varnum`'s entry for this attribute, if it has one.
function _entry_offset(buf, adr, varnum, zvar)
    for offset in OffsetsIterator(buf, zvar ? adr.AzEDRhead : adr.AgrEDRhead)
        aedr_num(buf, offset) == varnum && return offset
    end
    return nothing
end

# A global attribute holds all its entries; a variable attribute may have no entry for `varnum`.
@inline function _entries(la::LazyAttrib, buf, adr)
    needs_byte_swap = is_big_endian_encoding(la.cdf)
    isnothing(la.varnum) && return load_attribute_entries(buf, adr, needs_byte_swap)
    offset = _entry_offset(buf, adr, la.varnum, la.zvar)
    return isnothing(offset) ? nothing : load_aedr_data(buf, offset, needs_byte_swap)
end

# The variable's FILLVAL as stored, if its type has the size of the variable's and it fills one `esz`-byte element.
function fillval_bytes(vdr, cdf::CDFDataset, esz)
    buf = CDFBuffer(cdf)
    for adr_offset in OffsetsIterator(cdf)
        !is_global(buf, adr_offset) && name_equals(buf, _adr_name_pos(buf, adr_offset), "FILLVAL") || continue
        offset = _entry_offset(buf, ADR(buf, adr_offset), vdr.num, vdr.zvar)
        isnothing(offset) && return nothing
        datatype, NumElems, pos = aedr_value(buf, offset)
        type_size(datatype) == type_size(vdr.data_type) && NumElems * type_size(datatype) == esz || return nothing
        return buf.bytes[pos:(pos + esz - 1)]
    end
    return nothing
end

# First in-scope ADR from `offset` (named `name`, if given) with entries or nothing
@inline function _find_adr(la::LazyAttrib, offset::Int, name = nothing)
    buf = CDFBuffer(la.cdf)
    while offset != 0
        if _in_scope(la, buf, offset) &&
                (isnothing(name) || name_equals(buf, _adr_name_pos(buf, offset), name))
            adr = ADR(buf, offset)
            found = _entries(la, buf, adr)
            isnothing(found) || return (adr, found)
            isnothing(name) || return nothing # names are unique
        end
        offset = next_record_offset(buf, offset)
    end
    return nothing
end

function Base.iterate(la::LazyAttrib, offset::Int = Int(la.cdf.gdr.ADRhead))
    r = _find_adr(la, offset)
    isnothing(r) && return nothing
    adr, found = r
    return (Pair{String, valtype(la)}(adr_name(CDFBuffer(la.cdf), adr), found), Int(adr.ADRnext))
end

Base.IteratorSize(::Type{<:LazyAttrib{<:Any, <:Integer}}) = Base.SizeUnknown()
function Base.length(la::LazyAttrib)
    isnothing(la.varnum) || return count(Returns(true), la)
    buf = CDFBuffer(la.cdf)
    return count(offset -> is_global(buf, offset), OffsetsIterator(la.cdf))
end

function Base.getindex(la::LazyAttrib, name::AbstractString)
    at = get(la, name, nothing)
    isnothing(at) && throw(KeyError(name))
    return at
end

function Base.get(la::LazyAttrib, name::AbstractString, default = nothing)
    r = _find_adr(la, Int(la.cdf.gdr.ADRhead), String(name))
    return isnothing(r) ? default : r[2]
end

Base.get(la::LazyAttrib, name, default = nothing) = default

Base.haskey(la::LazyAttrib, name::AbstractString) = !isnothing(get(la, name, nothing))
Base.haskey(la::LazyAttrib, name) = false

function attribnames(cdf::CDFDataset; predicate = is_global)
    names = String[]
    buf = CDFBuffer(cdf)
    for offset in OffsetsIterator(cdf)
        adr = ADR(buf, offset)
        predicate(adr) && push!(names, adr_name(buf, adr))
    end
    return names
end
