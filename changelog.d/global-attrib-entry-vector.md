### Changed

- Global attribute loading avoids dynamic eltype widening so it compiles under `juliac --trim` and WasmCodegen (all-string attributes stay `Vector{String}`; numeric/mixed attributes return `Vector{Union{String, Vector}}`).
