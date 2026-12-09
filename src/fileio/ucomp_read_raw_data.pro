; docformat = 'rst'

;+
; Read a UCoMP raw data file.
;
; [NOTE]: always use `ucomp_read_raw_data` to read raw data along with keyword
; values set by epoch values. This will correct known issue with the raw data
; and metadata.
;
; :Params:
;   filename : in, required, type=string
;     FITS filename of UCoMP raw data file
;
; :Keywords:
;   primary_data : out, optional, type=float
;     set to a named variable to retrieve the data in the primary extension
;     (should always be 0.0)
;   primary_header : out, optional, type=strarr(n_keywords)
;     set to a named variable to retrieve the primary header
;   ext_data : out, optional, type="fltarr(nx, ny, n_polstates, n_cameras, n_exts)"
;     set to a named variable to retrieve the extension data
;   ext_headers : out, optional, type="list of strarr(n_ext_keywords)"
;     set to a named variable to retrieve the extension headers
;   n_extensions : out, optional, type=long
;     set to a named variable to retrieve the number of extensions
;   repair_routine : in, optional, type=string
;     call procedure given by this keyword to repair data, if present
;   badframes : in, optional, type=array of structures
;     to set specific frames to NaNs, set to an array of structures of the form:
;
;         replicate({filename: '', camera: 0L, extension: 0L, polstate: 0L}, $
;                   n_badframes)
;
;   metadata_fixes : in, optional, type=array of structures
;     to fix the value of FITS keyword values, set to an array of structures of
;     the form::
;
;         replicate({filename: '', extension: 0L, $
;                    keyword_name: '', keyword_value: ''}, $
;                   n_metadata_fixes)
;
;   all_zero : out, optional, type=byte
;     set to a named variable to retrieve whether any extension of the file was
;     identically zero
;   logger : in, optional, type=string
;     name of logger to output to
;-
pro ucomp_read_raw_data, filename, $
                         primary_data=primary_data, $
                         primary_header=primary_header, $
                         ext_data=ext_data, $
                         ext_headers=ext_headers, $
                         n_extensions=n_extensions, $
                         repair_routine=repair_routine, $
                         badframes=badframes, $
                         metadata_fixes=metadata_fixes, $
                         all_zero=all_zero, $
                         use_occulter_id=use_occulter_id, $
                         occulter_id=occulter_id, $
                         logger=logger
  compile_opt strictarr
  ;on_error, 2

  all_zero = 0B

  fits_open, filename, fcb, /no_abort, message=msg
  if (msg ne '') then message, msg

  n_extensions = fcb.nextend
  if (n_extensions lt 1) then begin
    fits_close, fcb
    message, string(file_basename(filename), $
                    format='(%"%s contains no extensions")')
  endif

  ; read primary header if requested
  if (arg_present(primary_header) || arg_present(primary_data)) then begin
    fits_read, filename, primary_data, primary_header, exten_no=0, $
               /header_only, /no_abort, message=msg
    if (msg ne '') then message, msg
  endif

  ; read extensions if requested
  if (arg_present(ext_data) || arg_present(ext_headers)) then begin
    if (arg_present(ext_headers)) then ext_headers = list()
    for e = 1L, n_extensions do begin
      fits_read, fcb, data, header, exten_no=e, /no_abort, message=msg

      ; truncate file if bad extension (if the first extension is bad just fail)
      bad_extension = msg ne ''
      if (bad_extension && e eq 1L) then message, msg
      if (bad_extension) then begin
        mg_log, '%s bad ext: %d', file_basename(filename), e, $
                name=logger, /warn
        n_extensions = e - 1L
        if (arg_present(ext_data)) then begin
          ext_data = ext_data[*, *, *, *, 0:n_extensions - 1L]
        endif

        ; truncate: don't read any more extensions
        break
      endif

      ; don't trust given DATATYPE, always calculate it from the hardware
      ; positions; set in the extension headers, so it can be trusted
      ; downstream in the pipeline
      datatype = ucomp_calculate_datatype(header)
      original_datatype = ucomp_getpar(header, 'DATATYPE')
      if (datatype ne original_datatype) then begin
        mg_log, 'calculated datatype (%s) != FITS keyword (%s)', $
                datatype, original_datatype, name=logger, /warn
      endif
      ucomp_addpar, header, 'DATATYPE', datatype

      if (arg_present(all_zero)) then begin
        ext_all_zero = array_equal(data, 0US)
        if (ext_all_zero gt 0) then begin
          mg_log, '%s ext %d all zero', $
                  file_basename(filename), e, $
                  name=logger, /warn
        endif
        all_zero or= ext_all_zero
      endif

      numsum = ucomp_getpar(header, 'NUMSUM')
      data = float(data) / numsum

      ; need to setup arrays the first time
      if (e eq 1 && arg_present(ext_data)) then begin
        type = 4   ; always convert to float
        dims = size(data, /dimensions)

        ext_data = make_array(dimension=[dims, n_extensions], type=type)
        is_science = make_array(n_extensions, type=1)
      endif

      if (arg_present(ext_data)) then begin
        ext_data[0, 0, 0, 0, e - 1] = data
        is_science[e - 1] = datatype eq 'sci'
      endif
      if (arg_present(ext_headers)) then ext_headers->add, header
    endfor
  endif

  fits_close, fcb

  n_file_badframes = 0L
  n_invalid_frames = 0L

  if (n_elements(badframes) gt 0L) then begin
    file_indices = where(badframes.filename eq file_basename(filename), n_file_badframes)
    if (n_file_badframes ne 0L) then begin
      file_badframes = badframes[file_indices]

      ; warn about invalid bad frame specifications
      invalid_frames_indices = where((file_badframes.polstate ge 4) $
                                       or (file_badframes.camera ge 2) $
                                       or (file_badframes.extension gt n_extensions), $
                                     n_invalid_frames)
      if (n_invalid_frames gt 0L) then begin
        mg_log, 'found %d invalid bad frame specification%s', $
                n_invalid_frames, $
                n_invalid_frames gt 1 ? 's' : '', $
                name=logger, /warn
        invalid_badframes = file_badframes[invalid_frames_indices]
        for i = 0L, n_invalid_frames - 1L do begin
          mg_log, 'invalid bad frame @ camera: %d, polstate: %d, ext: %d', $
                  (invalid_badframes[i]).camera, $
                  (invalid_badframes[i]).polstate, $
                  (invalid_badframes[i]).extension, $
                  name=logger, /warn
        endfor
      endif

      if (n_invalid_frames eq 0L) then begin
        ; log bad frames removed
        for f = 0L, n_file_badframes - 1L do begin
          ; only remove both cameras for science images, remove only bad frame
          ; for dark, flat, and cal files
          if (is_science[(file_badframes.extension)[f] - 1]) then begin
            mg_log, '%s: bad pol state %d, camera %d (removing both), ext %d', $
                    file_basename(filename), $
                    (file_badframes.polstate)[f], $
                    (file_badframes.camera)[f], $
                    (file_badframes.extension)[f], $
                    name=logger, /debug
            ext_data[*, *, $
                     (file_badframes.polstate)[f], $
                     *, $
                     (file_badframes.extension)[f] - 1] = !values.f_nan
          endif else begin
            mg_log, '%s: bad pol state %d, camera %d, ext %d', $
                    file_basename(filename), $
                    (file_badframes.polstate)[f], $
                    (file_badframes.camera)[f], $
                    (file_badframes.extension)[f], $
                    name=logger, /debug
            ext_data[*, *, $
                     (file_badframes.polstate)[f], $
                     (file_badframes.camera)[f], $
                     (file_badframes.extension)[f] - 1] = !values.f_nan
          endelse
        endfor
      endif
    endif
  endif

  if (arg_present(ext_headers) && (n_elements(metadata_fixes) gt 0L)) then begin
    file_indices = where(metadata_fixes.filename eq file_basename(filename) $
                           and metadata_fixes.extension gt 0, $
                         n_file_badmetadata)
    for f = 0L, n_file_badmetadata - 1L do begin
      fix = metadata_fixes[file_indices[f]]
      ext = fix.extension - 1
      if (metadata_fixes[file_indices[f]].keyword_name eq 'DATA') then begin
        if (arg_present(ext_data)) then begin
          ext_data[*, *, *, *, ext] = !values.f_nan
        endif
      endif else begin
        h = ext_headers[ext]
        ucomp_addpar, h, fix.keyword_name, fix.keyword_value
        ext_headers[ext] = h
      endelse
    endfor
  endif

  if (arg_present(primary_header) && (n_elements(metadata_fixes) gt 0L)) then begin
    file_indices = where(metadata_fixes.filename eq file_basename(filename) $
                           and metadata_fixes.extension eq 0, $
                         n_file_badmetadata)
    for f = 0L, n_file_badmetadata - 1L do begin
      fix = metadata_fixes[file_indices[f]]
      if (fix.keyword_name eq 'WAVOFF') then begin
        value = float(fix.keyword_value)
      endif else begin
        value = fix.keyword_value
      endelse
      ucomp_addpar, primary_header, fix.keyword_name, value
    endfor
  endif

  if (arg_present(primary_header)) then begin
    if (n_elements(ext_data) eq 0L) then begin
      n_total_frames = !null
    endif else begin
      dims = size(ext_data, /dimensions)
      n_total_frames = product(dims[2:*], /preserve_type)
    endelse
    ucomp_addpar, primary_header, 'NFRAME', n_total_frames, $
                  comment='total number of image frames in file', $
                  after='RCAMNUC'
    n_bad_frames = n_invalid_frames eq 0L ? n_file_badframes : 0L
    ucomp_addpar, primary_header, 'REMFRAME', n_bad_frames, $
                  comment='number of bad frames removed', $
                  after='NFRAME'
  endif

  if ((n_elements(occulter_id) gt 0L) && ~keyword_set(use_occulter_id)) then begin
    ucomp_addpar, primary_header, 'OCCLTRID', occulter_id
  endif

  ; repair data
  for r = 0L, n_elements(repair_routine) - 1L do begin
    call_procedure, repair_routine[r], primary_header, ext_data, ext_headers
  endfor
end


; main-level example program

; date = '20240409'
; date = '20220221'
; date = '20210715'
date = '20240330'
config_basename = 'ucomp.dawn.cfg'
config_filename = filepath(config_basename, $
                           subdir=['..', '..', '..', 'ucomp-config'], $
                           root=mg_src_root())
run = ucomp_run(date, 'test', config_filename)

l0_basedir = run->config('raw/basedir')
; l0_basename = '20240409.180009.92.ucomp.1079.l0.fts'
; l0_basename = '20220221.180817.95.ucomp.637.l0.fts'
l0_basename = '20240330.202229.24.ucomp.1074.l0.fts'
; l0_basename = '20210715.174001.86.ucomp.530.l0.fts'
l0_filename = filepath(l0_basename, subdir=date, root=l0_basedir)

run.datetime = strmid(l0_basename, 0, 15)

help, run->epoch('use_occulter_id')
help, run->epoch('occulter_id')
ucomp_read_raw_data, l0_filename, $
                     primary_header=primary_header, $
                     ext_data=data, $
                     ext_headers=headers, $
                     n_extensions=n_extensions, $
                     repair_routine=run->epoch('raw_data_repair_routine'), $
                     badframes=run.badframes, $
                     metadata_fixes=run.metadata_fixes, $
                     all_zero=all_zero, $
                     use_occulter_id=run->epoch('use_occulter_id'), $
                     occulter_id=run->epoch('occulter_id'), $
                     logger=run.logger_name

; bad frames for this file (l0_filename, camera, ext, polstate):
; 20240409.180009.92.ucomp.1079.l0.fts,       0,      31,       1
; print, total(finite(data[*, *, 1, 0, 30]), /integer), format='# finite values: %d'
; 
; averaged_basename = '20240409.180009.ucomp.1079.average_data.p5.fts'
; averaged_filename = filepath(averaged_basename, $
                             ; subdir=[date, 'level1', '01-average_data'], $
                             ; root=run->config('processing/basedir'))

; forward_function readfits
; averaged_im = readfits(averaged_filename, exten_no=1)
; average should be from extensions 1, 11, 21, 31

; computed_average = mean(data[*, *, *, *, [0, 10, 20, 30]], dimension=5, /nan)
; print, array_equal(averaged_im, computed_average) ? 'average equal' : 'average different'

print, n_extensions, format='n_extensions: %d'
print, n_elements(headers), format='no. ext headers: %d'
print, strjoin(strtrim(size(data, /dimensions), 2), ', '), format='data dims: %s'

obj_destroy, [headers, run]
mg_log, /quit

mg_image, bytscl(data[*, *, 0, 0, 37]), /new

end
