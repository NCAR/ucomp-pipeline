; docformat = 'rst'

;+
; Check the files of the wave region against the median of the files from the
; same program.
;
; :Params:
;   wave_region : in, required, type=string
;     wave region to process
;
; :Keywords:
;   run : in, required, type=object
;     UCoMP run object
;-
pro ucomp_l1_check_gbu_median_diff, wave_region, run=run
  compile_opt strictarr

  mg_log, 'starting...', name=run.logger_name, /info

  config_mask = ucomp_gbu_mask(run->config('gbu/mask'), wave_region, run=run)

  conditions = ucomp_gbu_conditions(wave_region, run=run)
  gbu_median_diff_indices = where(conditions.checker eq 'ucomp_gbu_median_diff')
  gbu_background_diff_indices = where(conditions.checker eq 'ucomp_gbu_background_diff')

  min_average_files = run->line(wave_region, 'gbu_min_files_for_stddev_diff')

  gbu_median_diff_mask = conditions[gbu_median_diff_indices[0]].mask
  gbu_background_diff_mask = conditions[gbu_background_diff_indices[0]].mask

  l1_dir = filepath('', $
                    subdir=[run.date, 'level1'], $
                    root=run->config('processing/basedir'))

  ; find programs
  program_names = run->get_programs(wave_region, count=n_programs)
  if (n_programs eq 0L) then begin
    mg_log, 'found no programs for %s nm science files', $
            wave_region, $
            name=run.logger_name, /info
    goto, done
  endif

  mg_log, 'found %s: %s', $
          mg_plural(n_programs, 'program'), $
          strjoin(program_names, ', '), $
          name=run.logger_name, /info

  ; average good (so far) files by program
  for program_number = 0L, n_programs - 1L do begin
    program_files = run->get_files(wave_region=wave_region, $
                                   program=program_names[program_number], $
                                   count=n_files)
    if (n_files eq 0L) then begin
      mg_log, 'no %s nm files in %s', $
              wave_region, program_names[program_number], $
              name=run.logger_name, /info
      continue
    endif else begin
      mg_log, 'checking %d %s nm files in %s', $
              n_files, wave_region, program_names[program_number], $
              name=run.logger_name, /info
    endelse

    ; filter out files with bad (so far) GBU
    good = bytarr(n_files)
    for f = 0L, n_files - 1L do begin
      good[f] = program_files[f].good && program_files[f].wrote_l1
    endfor
    good_files_indices = where(good eq 1, n_good_files)

    if (n_good_files lt min_average_files) then begin
      mg_log, 'not enough (%d < %d) good %s nm files in %s', $
              n_good_files, min_average_files, $
              wave_region, program_names[program_number], $
              name=run.logger_name, /info
      continue
    endif

    good_files = program_files[good_files_indices]

    radius = fltarr(n_good_files)
    post_angle = fltarr(n_good_files)
    for f = 0L, n_good_files - 1L do begin
      mg_log, 'file %d/%d: %s', $
              f + 1, n_good_files, good_files[f].l1_basename, $
              name=run.logger_name, /debug
      radius[f] = good_files[f].occulter_radius
      post_angle[f] = good_files[f].post_angle
    endfor
    median_radius = median(radius)
    median_post_angle = median(post_angle)

    good_filenames = strarr(n_good_files)
    median_backgrounds = fltarr(n_good_files)
    for f = 0L, n_good_files - 1L do begin
      good_filenames[f] = good_files[f].l1_filename
      median_backgrounds[f] = good_files[f].median_background
    endfor
    program_median_background = median(median_backgrounds)

    ucomp_average_l1_files, good_filenames, $
                            mean_averaged_data=mean_data, $
                            median_averaged_data=median_data, $
                            sigma_data=sigma_data, $
                            min_sigma_files=1, $
                            ; mean_averaged_background=mean_background, $
                            ; median_averaged_background=median_background, $
                            ; sigma_background=sigma_background, $
                            logger_name=run.logger_name, $
                            min_threshold=run->line(wave_region, $
                                                    'gbu_min_mask_for_stddev_diff'), $
                            run=run

    if (n_elements(mean_data) eq 0L) then begin
      mg_log, 'no average produced in %s nm files in %s', $
              wave_region, program_names[program_number], $
              name=run.logger_name, /info
      continue
    endif

    dims = size(mean_data, /dimensions)
    mask = ucomp_annulus(1.1 * median_radius, 1.5 * median_radius, dimensions=dims)
    mask *= ucomp_post_mask(dims, median_post_angle, post_width=60.0)

    ; for *every* file, compute its number of standard deviations from the median
    for f = 0L, n_files - 1L do begin
      if (~program_files[f].wrote_l1) then continue

      mg_log, '%s', program_files[f].l1_basename, name=run.logger_name, /debug

      run.datetime = strmid(program_files[f].l1_basename, 0, 15)
      gbu_mask = config_mask $
        and ucomp_gbu_mask(run->epoch('gbu_mask'), wave_region, run=run)

      ; mark files bad if larger than threshold number of standard deviations
      ucomp_read_l1_data, filepath(program_files[f].l1_basename, root=l1_dir), $
                          primary_header=primary_header, $
                          ext_data=ext_data, $
                          ext_headers=ext_headers, $
                          ; background_data=background_data, $
                          ; background_headers=background_headers, $
                          n_wavelengths=n_wavelengths

      unique_wavelengths = program_files[f].unique_wavelengths
      dims = size(ext_data, /dimensions)
      sigma = fltarr(dims[2], dims[3]) + !values.f_nan

      blue_reference_wavelength = run->line(wave_region, $
                                            'blue_reference_wavelength', $
                                            found=blue_reference_found)
      center_wavelength         = run->line(wave_region, $
                                            'center_wavelength')
      red_reference_wavelength  = run->line(wave_region, $
                                            'red_reference_wavelength', $
                                            found=red_reference_found)
      ucomp_find_fit_wavelengths, blue_reference_wavelength, $
                                  center_wavelength, $
                                  red_reference_wavelength, $
                                  unique_wavelengths, $
                                  blue_index=blue_index, $
                                  center_index=center_index, $
                                  red_index=red_index

      ; do like in CoMP now:
      ;   - only for I (I = (I_center + I_red + I_blue) / 2?)
      ;   - form diff = image - median(good_images)
      ;   - if stddev(diff) > 2.5, the file is bad

      intensity = total(ext_data[*, *, 0, [blue_index, center_index, red_index]], 4, /preserve_type) / 2.0
      diff = intensity - median_data[*, *, 0]

      ; check I
      program_files[f].max_i_sigma = stddev(diff, /nan)

      ; skip checking the median diff GBU test for this file if it is turned
      ; off, but only after calculating the max_i_sigma so that it can be
      ; reported in the gbu.log file
      if (~gbu_mask[gbu_median_diff_indices[0]]) then continue

      if (program_files[f].max_i_sigma gt run->line(wave_region, 'gbu_max_stddev_i')) then begin
        program_files[f].gbu = gbu_median_diff_mask
      endif

      ; do not check Q and V now

      ; do not check V

      ; check background
;       background_percent_diff = 100.0 * (program_files[f].median_background -  program_median_background) $
;                                   / program_median_background
; 
;       mg_log, 'background %% diff: %0.1f %%', $
;               background_percent_diff, $
;               name=run.logger_name, /debug
;       mg_log, 'max background %% diff: %0.1f%% (threshold: %0.1f %%)', $
;               max(background_percent_diff), $
;               run->line(wave_region, 'gbu_max_background_increase'), $
;               name=run.logger_name, /debug

      ; not performing this check right now, but writing % diff in logs
      ; if (max(background_percent_diff) gt run->line(wave_region, 'gbu_max_background_increase')) then begin
      ;   program_files[f].gbu = gbu_background_diff_mask
      ; endif
    endfor
  endfor

  done:
  mg_log, 'done', name=run.logger_name, /info
end
