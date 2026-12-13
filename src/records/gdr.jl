"""
Global Descriptor Record (GDR) - contains global information about the CDF file
Points to variable and attribute descriptor records
"""
struct GDR{RS}
    # header::Header
    rVDRhead::RS    # Offset to first r-variable descriptor record
    zVDRhead::RS    # Offset to first z-variable descriptor record
    ADRhead::RS     # Offset to first attribute descriptor record
    eof::RS          # End of file offset
    NrVars::Int32      # Number of r-variables
    num_attr::Int32     # Number of attributes
    r_max_rec::Int32    # Maximum record number for r-variables
    r_num_dims::Int32   # Number of dimensions for r-variables
    NzVars::Int32      # Number of z-variables
    # uir_head::Int64     # Unused internal record head
    # rfu_c::Int32        # Reserved field C
    # leap_second_last_updated::Int32
    # rfu_e::Int32        # Reserved field E
    pos::Int
    # r_dim_sizes::Vector{Int32}  # Dimension sizes for r-variables
end


@inline function GDR(buf::CDFBuffer{RS}, offset) where {RS}
    pos = check_record_type(2, buf, offset)
    fields, pos = read_be_fields(buf.bytes, pos, GDR{RS}, Val(1:9))
    return GDR(fields..., pos)
end
