; docformat = 'rst'

;+
; Check median dark values by camera are in a nominal range. This test does not
; fail, but set frames that are too to NaN. It records the number of frames
; knocked out in the file attributes `rcam_bad_dark_frames` and
; `rcam_bad_dark_frames`.
;
; :Returns:
;   `0UL` if `file` passed this test, `1UL` if not
;
; :Params:
;   file : in, required, type=object
;     `ucomp_file` object
;   primary_header : in, required, type=strarr
;     primary header for the given file
;   ext_data : in, required, type="fltarr(nx, ny, n_polstates, n_cameras, n_exts)"
;     extension data
;   ext_headers : in, required, type=list
;     list of extension headers, each a `strarr`
;
; :Keywords:
;   run : in, required, type=object
;     `ucomp_run` object
;-
function ucomp_quality_dark_values, file, $
                                    primary_header, $
                                    ext_data, $
                                    ext_headers, $
                                    run=run
  compile_opt strictarr

  ; only check darks
  is_dark = strtrim(ucomp_calculate_datatype(ext_headers[0]), 2) eq 'dark'
  if (~is_dark) then return, 0UL

  rcam_nuc = ucomp_getpar(primary_header, 'RCAMNUC')
  tcam_nuc = ucomp_getpar(primary_header, 'TCAMNUC')

  rcam_nuc = strlowcase((rcam_nuc.replace(' + ', '+')).replace(' ', '-'))
  tcam_nuc = strlowcase((tcam_nuc.replace(' + ', '+')).replace(' ', '-'))

  quality_rcam_dark_range = run->epoch('quality_rcam_dark_' + rcam_nuc + '_range', found=rcam_found)
  quality_tcam_dark_range = run->epoch('quality_tcam_dark_' + tcam_nuc + '_range', found=tcam_found)

  if (~rcam_found) then begin
    mg_log, 'no quality dark values for RCAM with NUC=%s', rcam_nuc, $
            name=run.logger_name, /warn
  endif
  if (~tcam_found) then begin
    mg_log, 'no quality dark values for TCAM with NUC=%s', tcam_nuc, $
            name=run.logger_name, /warn
  endif
  if (~rcam_found || ~tcam_found) then return, 0UL

  dims = size(ext_data, /dimensions)

  r_outer = run->epoch('field_radius')
  field_mask = ucomp_field_mask(dims[0:1], r_outer)
  field_mask_indices = where(field_mask, /null)

  n_polstates = dims[3]
  n_extensions = dims[4]

  rcam_bad_dark_frames = 0L
  tcam_bad_dark_frames = 0L

  for e = 0L, n_extensions - 1L do begin
    for p = 0L, n_polstates - 1L do begin
      rcam = reform(ext_data[*, *, p, 0, e])
      tcam = reform(ext_data[*, *, p, 1, e])
      rcam_median = median(rcam[field_mask_indices])
      tcam_median = median(tcam[field_mask_indices])

;       mg_log, 'RCAM[p=%d,e=%d] median %0.1f, threshold [%0.1f, %0.1f]', $
;               p, e + 1L, rcam_median, quality_rcam_dark_range, $
;               name=run.logger_name, /debug
;       mg_log, 'TCAM[p=%d,e=%d] median %0.1f, threshold [%0.1f, %0.1f]', $
;               p, e + 1L, tcam_median, quality_tcam_dark_range, $
;               name=run.logger_name, /debug

      if ((rcam_median lt quality_rcam_dark_range[0])) then begin
        mg_log, 'RCAM[p=%d,e=%d] median %0.1f < threshold (%0.1f)', $
                p, e + 1L, rcam_median, quality_rcam_dark_range[0], $
                name=run.logger_name, /warn
        rcam_bad_dark_frames += 1L
        ext_data[*, *, p, 0, e] = !values.f_nan
      endif

      if ((rcam_median gt quality_rcam_dark_range[1])) then begin
        mg_log, 'RCAM[p=%d,e=%d] median %0.1f > threshold (%0.1f)', $
                p, e + 1L, rcam_median, quality_rcam_dark_range[1], $
                name=run.logger_name, /warn
        rcam_bad_dark_frames += 1L
        ext_data[*, *, p, 0, e] = !values.f_nan
      endif

      if ((tcam_median lt quality_tcam_dark_range[0])) then begin
        mg_log, 'TCAM[p=%d,e=%d] median %0.1f < threshold (%0.1f)', $
                p, e + 1L, tcam_median, quality_tcam_dark_range[0], $
                name=run.logger_name, /warn
        tcam_bad_dark_frames += 1L
        ext_data[*, *, p, 1, e] = !values.f_nan
      endif

      if ((tcam_median gt quality_tcam_dark_range[1])) then begin
        mg_log, 'TCAM[p=%d,e=%d] median %0.1f > threshold (%0.1f)', $
                p, e + 1L, tcam_median, quality_tcam_dark_range[1], $
                name=run.logger_name, /warn
        tcam_bad_dark_frames += 1L
        ext_data[*, *, p, 1, e] = !values.f_nan
      endif
    endfor
  endfor

  file.rcam_bad_dark_frames = rcam_bad_dark_frames
  file.tcam_bad_dark_frames = tcam_bad_dark_frames

  return, 0UL
end
