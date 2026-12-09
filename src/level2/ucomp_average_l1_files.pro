; docformat = 'rst'

;+
; Average an array of files.
;
; :Params:
;   l1_filenames : in, required, type=strarr
;     UCoMP L1 filenames for files to average
;   output_filenames : in, optional, type=strarr(3)
;     filenames of average files (mean, median, sigma); if not present, do not
;     write the output file; must be in the order mean, median, sigma
;
; :Keywords:
;   mean_averaged_data : out, optional, type="fltarr(nx, ny, n_pol_state, n_wavelength)"
;     set to a named variable to retrieve the mean averaged data
;   median_averaged_data : out, optional, type="fltarr(nx, ny, n_pol_state, n_wavelength)"
;     set to a named variable to retrieve the median averaged data
;   sigma_data : out, optional, type="fltarr(nx, ny, n_pol_state, n_wavelength)"
;     set to a named variable to retrieve the standard deviation data
;   mean_averaged_background : out, optional, type="fltarr(nx, ny, n_pol_state, n_wavelength)"
;     set to a named variable to retrieve the mean averaged background
;   median_averaged_background : out, optional, type="fltarr(nx, ny, n_pol_state, n_wavelength)"
;     set to a named variable to retrieve the median averaged background
;   sigma_background : out, optional, type="fltarr(nx, ny, n_pol_state, n_wavelength)"
;     set to a named variable to retrieve the standard deviation of the
;     background
;   min_sigma_files : in, optional, type=integer
;     minimum number of files to average in order to produce a median or sigma
;     file
;   min_threshold : in, optional, type=float
;     set to a value to mask out values below the threshold
;   logger_name : in, optional, type=string
;     logger to send log output to
;   run : in, optional, type=object
;     UCoMP run object, only needed to produce display images
;-
pro ucomp_average_l1_files, l1_filenames, $
                            output_filenames, $
                            mean_averaged_data=mean_averaged_data, $
                            median_averaged_data=median_averaged_data, $
                            sigma_data=sigma_data, $
                            mean_averaged_background=mean_averaged_background, $
                            median_averaged_background=median_averaged_background, $
                            sigma_background=sigma_background, $
                            min_sigma_files=min_sigma_files, $
                            min_threshold=min_threshold, $
                            logger_name=logger_name, $
                            run=run
  compile_opt idl2

  catch, error
  if (error ne 0) then begin
    catch, /cancel
    mg_log, /last_error, name=logger_name
    goto, done
  endif

  n_files = n_elements(l1_filenames)

  ok = bytarr(n_files)
  for f = 0L, n_files - 1L do begin
    ok[f] = file_test(l1_filenames[f], /regular)
  endfor

  ok_indices = where(ok gt 0L, n_ok_files, /null)
  ok_files = l1_filenames[ok_indices]

  if (n_ok_files eq 0L) then begin
    mg_log, 'no OK files to average', name=logger_name, /warn
    goto, done
  endif

  averaged_primary_header = headfits(ok_files[0])

  sgs_keywords = ['SGSSCINT', $
                  'SGSDIMV', $
                  'SGSDIMS', $
                  'SGSSUMV', $
                  'SGSSUMS', $
                  'SGSRAV', $
                  'SGSRAS', $
                  'SGSDECV', $
                  'SGSDECS', $
                  'SGSLOOP', $
                  'SGSRAZR', $
                  'SGSDECZR']
  n_sgs_keywords = n_elements(sgs_keywords)
  sgs_values = fltarr(n_sgs_keywords) + !values.f_nan
  sgs_counts = lonarr(n_sgs_keywords)

  temp_bases = ['RACK', 'LCVR1', 'LCVR2', 'LCVR3', 'LNB1', 'MOD', 'LNB2', $
                'LCVR4', 'LCVR5', 'BASE']
  temp_keywords = ['T_' + temp_bases, $
                   'TU_' + temp_bases, $
                   'TU_C0ARR', $
                   'TU_C0PCB', $
                   'TU_C1ARR', $
                   'TU_C1PCB']
  n_temp_keywords = n_elements(temp_keywords)
  temp_values = fltarr(n_temp_keywords) + !values.f_nan
  temp_counts = lonarr(n_temp_keywords)

  ; first pass of files: get list of wavelengths
  all_wavelengths = list()
  for f = 0L, n_ok_files - 1L do begin
    mg_log, '%d/%d: %s', $
            f + 1L, n_ok_files, file_basename(ok_files[f]), $
            name=logger_name, /debug

    ucomp_read_l1_data, ok_files[f], $
                        primary_header=primary_header, $
                        ext_headers=ext_headers
    for e = 0L, n_elements(ext_headers) - 1L do begin
      wavelength = string(ucomp_getpar(ext_headers[e], 'WAVELNG'), format='(F0.3)')
      all_wavelengths->add, wavelength
    endfor
    for s = 0L, n_sgs_keywords - 1L do begin
      sgsv = ucomp_getpar(primary_header, sgs_keywords[s], found=found)
      if (found && (n_elements(sgsv) gt 0L)) then begin
        sgs_counts[s] += 1L
        if (sgs_counts[s] eq 1L) then begin
          sgs_values[s] = sgsv
        endif else begin
          sgs_values[s] += sgsv
        endelse
      endif
    endfor
    for t = 0L, n_temp_keywords - 1L do begin
      temp = ucomp_getpar(primary_header, temp_keywords[t], found=found)
      if (found && (n_elements(temp) gt 0L)) then begin
        temp_counts[t] += 1L
        if (temp_counts[t] eq 1L) then begin
          temp_values[t] = temp
        endif else begin
          temp_values[t] += temp
        endelse
      endif
    endfor
    obj_destroy, ext_headers
  endfor

  all_wavelengths_array = all_wavelengths->toArray()
  obj_destroy, all_wavelengths

  for s = 0L, n_sgs_keywords - 1L do begin
    if (sgs_counts[s] gt 0L) then sgs_values[s] /= sgs_counts[s]
    ucomp_addpar, averaged_primary_header, sgs_keywords[s], sgs_values[s]
  endfor

  for t = 0L, n_temp_keywords - 1L do begin
    if (temp_counts[t] gt 0L) then temp_values[t] /= temp_counts[t]
    ucomp_addpar, averaged_primary_header, temp_keywords[t], temp_values[t]
  endfor

  if (n_elements(all_wavelengths_array) eq 0L) then begin
    all_wavelengths = all_wavelengths_array
    n_unique_wavelengths = 0L
  endif else begin
    all_wavelengths = all_wavelengths_array[sort(all_wavelengths_array)]
    all_wavelengths = all_wavelengths[uniq(all_wavelengths)]
    n_unique_wavelengths = n_elements(all_wavelengths)
  endelse

  ucomp_read_l1_data, ok_files[0], $
                      primary_data=primary_data, $
                      ext_data=ext_data

  dims = size(ext_data, /dimensions)
  mean_averaged_data = make_array(dimension=[dims[0:2], n_unique_wavelengths], $
                                  type=size(ext_data, /type)) + !values.f_nan
  mean_averaged_background = make_array(dimension=[dims[0:2], n_unique_wavelengths], $
                                        type=size(ext_data, /type)) + !values.f_nan

  median_averaged_data = mean_averaged_data
  median_averaged_background = mean_averaged_background
  sigma_data = mean_averaged_data
  sigma_background = mean_averaged_background
  sum2_data = mean_averaged_data
  sum2_background = mean_averaged_background

  averaged_headers = list()
  averaged_background_headers = list()

  ; second pass of files: compute total and number of extensions for each
  ; wavelength
  for w = 0L, n_unique_wavelengths - 1L do begin
    mg_log, 'averaging wavelength %d/%d: %0.3f nm', $
            w + 1L, $
            n_unique_wavelengths, $
            all_wavelengths[w], $
            name=logger_name, $
            /info

    mean_wavelength_data = make_array(dimension=[dims[0:2], n_ok_files], $
                                      type=size(ext_data, /type)) + !values.f_nan
    median_wavelength_data = make_array(dimension=[dims[0:2], n_ok_files], $
                                        type=size(ext_data, /type)) + !values.f_nan
    sum2_wavelength_data = make_array(dimension=[dims[0:2], n_ok_files], $
                                      type=size(ext_data, /type)) + !values.f_nan
    mean_background_data = make_array(dimension=[dims[0:2], n_ok_files], $
                                      type=size(ext_data, /type)) + !values.f_nan
    median_background_data = make_array(dimension=[dims[0:2], n_ok_files], $
                                        type=size(ext_data, /type)) + !values.f_nan
    sum2_background_data = make_array(dimension=[dims[0:2], n_ok_files], $
                                      type=size(ext_data, /type)) + !values.f_nan
    for f = 0L, n_ok_files - 1L do begin
      ucomp_read_l1_data, ok_files[f], $
                          primary_header=primary_header, $
                          ext_data=ext_data, $
                          ext_headers=ext_headers, $
                          background_data=ext_background_data, $
                          background_headers=background_headers, $
                          n_wavelengths=n_wavelengths

      file_wavelengths = strarr(n_wavelengths)
      for e = 0L, n_wavelengths - 1L do begin
        file_wavelengths[e] = string(ucomp_getpar(ext_headers[e], 'WAVELNG'), $
                                     format='(F0.3)')
      endfor

      ; mask out with NaNs any elements that are below the minimum threshold,
      ; if there is a minimum threshold
      if (n_elements(min_threshold) gt 0L) then begin
        low_indices = where(ext_data lt min_threshold, n_low_indices)
        if (n_low_indices gt 0L) then ext_data[low_indices] = !values.f_nan
      endif

      matching_indices = where(file_wavelengths eq all_wavelengths[w], n_matches)
      case n_matches of
        0L:
        1L: begin
            mean_wavelength_data[*, *, *, f] = ext_data[*, *, *, matching_indices[0]]
            median_wavelength_data[*, *, *, f] = ext_data[*, *, *, matching_indices[0]]
            sum2_wavelength_data[*, *, *, f] = (ext_data[*, *, *, matching_indices[0]])^2
            mean_background_data[*, *, *, f] = ext_background_data[*, *, *, matching_indices[0]]
            median_background_data[*, *, *, f] = ext_background_data[*, *, *, matching_indices[0]]
            sum2_background_data[*, *, *, f] = (ext_background_data[*, *, *, matching_indices[0]])^2
            if (f eq 0L) then begin
              averaged_headers->add, ext_headers[matching_indices[0]]
              averaged_background_headers->add, background_headers[matching_indices[0]]
            endif
          end
        else: begin
            mean_wavelength_data[*, *, *, f] = mean(ext_data[*, *, *, matching_indices], $
                                                    dimension=4, /nan)
            median_wavelength_data[*, *, *, f] = median(ext_data[*, *, *, matching_indices], $
                                                        dimension=4, /even)
            sum2_wavelength_data[*, *, *, f] = total((ext_data[*, *, *, matching_indices])^2, $
                                                     4, /nan, /preserve_type)
            mean_background_data[*, *, *, f] = mean(ext_background_data[*, *, *, matching_indices], $
                                                    dimension=4, /nan)
            median_background_data[*, *, *, f] = median(ext_background_data[*, *, *, matching_indices], $
                                                        dimension=4, /even)
            sum2_background_data[*, *, *, f] = total((ext_background_data[*, *, *, matching_indices])^2, $
                                                     4, /nan, /preserve_type)
            if (f eq 0L) then begin
              averaged_headers->add, ext_headers[matching_indices[0]]
              averaged_background_headers->add, background_headers[matching_indices[0]]
            endif
          end
      endcase

      obj_destroy, [ext_headers, background_headers]
    endfor

    first_primary_header = headfits(ok_files[0])
    last_primary_header = headfits(ok_files[-1])

    ucomp_addpar, averaged_primary_header, 'DATE-OBS', $
                  ucomp_getpar(first_primary_header, 'DATE-OBS')
    ucomp_addpar, averaged_primary_header, 'DATE-END', $
                  ucomp_getpar(last_primary_header, 'DATE-END'), $
                  comment='[UT] date/time when obs ended', $
                  after='DATE-OBS'
    ucomp_addpar, averaged_primary_header, 'NUMWAVE', n_unique_wavelengths
    ucomp_addpar, averaged_primary_header, 'NUMFILES', n_ok_files, $
                  comment='number of level 1 files averaged', $
                  after='NUMBEAM'

    if (size(mean_wavelength_data, /n_dimensions) gt 3L) then begin
      mean_averaged_data[*, *, *, w] = mean(mean_wavelength_data, dimension=4, /nan)
      mean_averaged_background[*, *, *, w] = mean(mean_background_data, dimension=4, /nan)
      median_averaged_data[*, *, *, w] = median(median_wavelength_data, dimension=4, /even)
      median_averaged_background[*, *, *, w] = median(median_background_data, dimension=4, /even)
      sigma_data[*, *, *, w] = mean(mean_wavelength_data, dimension=4, /nan)
      sigma_background[*, *, *, w] = mean(mean_background_data, dimension=4, /nan)
      sum2_data[*, *, *, w] = total(sum2_wavelength_data, 4, /nan, /preserve_type)
      sum2_background[*, *, *, w] = total(sum2_background_data, 4, /nan, /preserve_type)
    endif else begin
      mean_averaged_data[*, *, *, w] = mean_wavelength_data
      mean_averaged_background[*, *, *, w] = mean_background_data
      median_averaged_data[*, *, *, w] = median_wavelength_data
      median_averaged_background[*, *, *, w] = median_background_data
      sum2_data[*, *, *, w] = sum2_wavelength_data
      sum2_background[*, *, *, w] = sum2_background_data
    endelse
  endfor

  sigma_data = sqrt(sum2_data / double(n_ok_files) - mean_averaged_data^2)
  sigma_background = sqrt(sum2_background / double(n_ok_files) - mean_averaged_background^2)

  ; if you don't have more than min_sigma_files good files, then only write
  ; mean (output files are always in 1. mean, 2. median, and 3. sigma order)
  n_methods = n_elements(output_filenames)
  if (n_elements(min_sigma_files) gt 0L) then begin
    if (n_ok_files lt min_sigma_files) then n_methods = 1
  endif

  for m = 0, n_methods - 1L do begin
    case m of
      0: begin
          averaged_data = mean_averaged_data
          averaged_background = mean_averaged_background
        end
      1: begin
          averaged_data = median_averaged_data
          averaged_background = median_averaged_background
        end
      2: begin
          averaged_data = sigma_data
          averaged_background = sigma_background
        end
    endcase

    mg_log, 'writing %s...', file_basename(output_filenames[m]), name=logger_name, /info
    ucomp_write_fits_file, output_filenames[m], $
                           averaged_primary_header, $
                           averaged_data, $
                           averaged_headers, $
                           averaged_background, $
                           averaged_background_headers, $
                           logger_name=logger_name

    wave_region = ucomp_getpar(averaged_primary_header, 'FILTER')
    occulter_radius = ucomp_getpar(averaged_primary_header, 'RADIUS')

    if (obj_valid(run)) then begin
      ucomp_write_iquv_image, averaged_data, $
                              file_basename(output_filenames[m]), $
                              wave_region, $
                              float(all_wavelengths), $
                              occulter_radius=occulter_radius, $
                              /daily, sigma=m eq 2, $
                              run=run
  
      post_angle = ucomp_getpar(averaged_primary_header, 'POST_ANG')
      p_angle = ucomp_getpar(averaged_primary_header, 'SOLAR_P0')
      ucomp_write_all_iquv_image, averaged_data, $
                                  averaged_background, $
                                  file_basename(output_filenames[m]), $
                                  wave_region, $
                                  float(all_wavelengths), $
                                  occulter_radius, $
                                  post_angle, $
                                  p_angle, $
                                  /daily, sigma=m eq 2, $
                                  run=run
    endif
  endfor

  obj_destroy, [averaged_headers, averaged_background_headers]

  done:
end


; main-level example program

date = '20240409'
config_basename = 'ucomp.latest.cfg'
config_filename = filepath(config_basename, $
                           subdir=['..', '..', '..', 'ucomp-config'], $
                           root=mg_src_root())
run = ucomp_run(date, 'test', config_filename)

l1_dir = filepath('', $
                  subdir=[date, 'level1'], $
                  root=run->config('processing/basedir'))
basenames = ['20240409.190537.ucomp.1074.l1.p7.fts', $
             '20240409.191848.ucomp.1074.l1.p7.fts']
l1_filenames = filepath(basenames, root=l1_dir)

l2_dir = filepath('', $
                  subdir=[run.date, 'level2'], $
                  root=run->config('processing/basedir'))
output_basenames = '20240409.ucomp.1074.l1.feXIII_cross_calibration.' + ['mean', 'median', 'sigma'] + '.fts'
output_filenames = filepath(output_basenames, root=l2_dir)

ucomp_average_l1_files, l1_filenames, $
                        output_filenames, $
                        mean_averaged_data=mean_averaged_data, $
                        median_averaged_data=median_averaged_data, $
                        sigma_data=sigma_data, $
                        logger_name=run.logger_name, $
                        min_average_files=2, $
                        run=run

obj_destroy, run

end
