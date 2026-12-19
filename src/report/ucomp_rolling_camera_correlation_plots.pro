; docformat = 'rst'

;+
; Plot camera correlation value (`CAMCORR` in the FITS headers) over the
; mission or `n_days` days.
;
; :Params:
;   wave_region : in, required, type=string
;     wave region, e.g., "1074"
;   db : in, required, type=object
;     `UCoMPdbMySQL` object
;
; :Keywords:
;   n_days : in, optional, type=int
;     number of days to go back from processed date; if not present, does a
;     mission plot
;   run : in, required, type=object
;     `ucomp_run` object
;-
pro ucomp_rolling_camera_correlation_plots, wave_region, db, n_days=n_days, run=run
  compile_opt strictarr

  date_components = long(ucomp_decompose_date(run.date))
  end_jd = julday(date_components[1], date_components[2], date_components[0], 0, 0, 0)

  ; up to 6 am the next day
  end_jd += 1.0D + 6.0D / 24.0D

  caldat, end_jd, end_month, end_day, end_year
  end_date = string(end_year, end_month, end_day, $
                    format='%04d-%02d-%02d')

  ; get product index for L1 files
  q = 'select * from mlso_producttype where producttype=''IQUV'' and description like ''UCoMP%%'';'
  producttype_results = db->query(q, status=status, sql_statement=sql)
  if (status ne 0L) then goto, done
  producttype_index = producttype_results.producttype_id

  ; Basic SQL query is:
  ;
  ; select date_obs, camera_correlation
  ; from ucomp_file
  ; where wave_region='789' and date_obs between '2026-12-01' and '2026-12-17'
  ; order by date_obs;

  if (n_elements(n_days) eq 0L) then begin
    query = 'select date_obs, camera_correlation from ucomp_file where wave_region=''%s'' and producttype_id=%d and date_obs < ''%s'' order by date_obs;'
    data = db->query(query, wave_region, producttype_index, end_date, $
                    count=n_sci, error=error, fields=fields, sql_statement=sql)
  endif else begin
    start_jd = end_jd - n_days - 0.5
    caldat, start_jd, start_month, start_day, start_year
    start_date = string(start_year, start_month, start_day, $
                        format='%04d-%02d-%02d')
    query = 'select date_obs, camera_correlation from ucomp_file where wave_region=''%s'' and producttype_id=%d and date_obs between ''%s'' and ''%s'' order by date_obs;'
    data = db->query(query, wave_region, producttype_index, $
                     start_date, end_date, $
                     count=n_sci, error=error, fields=fields, sql_statement=sql)
  endelse

  if (n_sci eq 0L) then begin
    mg_log, 'no %s nm sci data found', wave_region, name=run.logger_name, /warn
    goto, done
  endif else begin
    mg_log, '%d %s nm sci found', n_sci, wave_region, $
            name=run.logger_name, /info
  endelse

  if (n_elements(n_days) eq 0L) then begin
    start_jd = ucomp_dateobs2julday((data.date_obs)[0]) - 0.5 - 10.0D / 24.0D
    caldat, start_jd, start_month, start_day, start_year
    start_date = string(start_year, start_month, start_day, $
                        format='%04d-%02d-%02d')
  endif

  camera_correlation = data.camera_correlation

  jds = ucomp_dateobs2julday(data.date_obs)
  format = '(C(CYI4.4, "-", CMoI2.2, "-", CDI2.2))'

  camera_correlation_range = [0.0, 1.0]

  ; save original graphics settings
  original_device = !d.name

  ; setup graphics device
  set_plot, 'Z'
  device, get_decomposed=original_decomposed
  tvlct, original_rgb, /get
  device, decomposed=0, $
          set_pixel_depth=8, $
          set_resolution=[800, 300]

  tvlct, 0, 0, 0, 0
  tvlct, 255, 255, 255, 1
  tvlct, 255, 0, 0, 2
  tvlct, 100, 100, 255, 3
  tvlct, r, g, b, /get

  axis_color       = 0
  background_color = 1
  clip_color       = 2
  plot_color       = 3

  psym             = 6
  symsize          = 0.25

  charsize = 0.9

  !null = label_date(date_format='%Y-%N-%D')

  month_ticks = mg_tick_locator([start_jd, end_jd], /months)
  if (n_elements(month_ticks) gt 0L) then begin
    month_ticks = month_ticks[0:*:3]
    while (n_elements(month_ticks) gt 8) do begin
      month_ticks = month_ticks[0:*:2]
    endwhile
  endif

  plot, [jds], [camera_correlation], /nodata, $
        charsize=charsize, $
        title=string(wave_region, start_date, $
                     format='%s nm camera correlation vs. time since %s'), $
        color=axis_color, background=background_color, $
        xtitle='Date', $
        xstyle=1, xrange=[start_jd, end_jd], $
        xtickformat='label_date', $
        xtickv=month_ticks, $
        xticks=n_elements(month_ticks) gt 0L ? n_elements(month_ticks) - 1L : 5L, $
        xminor=3, $
        ytitle='Camera correlation', $
        ystyle=1, yrange=camera_correlation_range
  mg_range_oplot, [jds], $
                  camera_correlation_range[0] > [camera_correlation] < camera_correlation_range[1], $
                  psym=psym, symsize=symsize, $
                  linestyle=0, color=plot_color, $
                  clip_color=clip_color, clip_psym=7, clip_symsize=1.0

  ; save plots image file
  if (n_elements(n_days) gt 0L) then begin
    if (n_days eq 365L) then begin
      timespan_name = 'yearly'
    endif else begin
      timespan_name = string(n_days, format='%dday')
    endelse
  endif else begin
    timespan_name = 'mission'
  endelse
  output_filename = filepath(string(run.date, wave_region, timespan_name, $
                                    format='(%"%s.ucomp.%s.%s.camcorr.gif")'), $
                             subdir=ucomp_decompose_date(run.date), $
                             root=run->config('engineering/basedir'))
  write_gif, output_filename, tvrd(), r, g, b

  done:
  if (n_elements(original_rgb) gt 0L) then tvlct, original_rgb
  if (n_elements(original_decomposed) gt 0L) then device, decomposed=original_decomposed
  if (n_elements(original_device) gt 0L) then set_plot, original_device

  mg_log, 'done', name=run.logger_name, /info
end


; main-level examle program

date = '20240409'
wave_regions = ['637', '789', '1074', '1079']

config_basename = 'ucomp.latest.cfg'
config_filename = filepath(config_basename, $
                           subdir=['..', '..', '..', 'ucomp-config'], $
                           root=mg_src_root())

run = ucomp_run(date, 'test', config_filename)

db = ucomp_db_connect(run->config('database/config_filename'), $
                      run->config('database/config_section'), $
                      logger_name=run.logger_name, $
                      log_statements=run->config('database/log_statements'), $
                      status=status)

for w = 0L, n_elements(wave_regions) - 1L do begin
  ucomp_rolling_camera_correlation_plots, wave_regions[w], db, n_days=14, run=run
endfor

obj_destroy, [db, run]

end
