; docformat = 'rst'

;+
; Determine occulter center guess.
;
; :Returns:
;   `fltarr(2)`
;
; :Params:
;   bkg : in, required, type="fltarr(nx, ny)"
;     background image to use to find occulter
;   camera_index : in, required, type=int
;     camera number: 0 (RCAM) or 1 (TCAM)
;   datetime : in, required, type=string
;     date/time in one of the formats required by `ucomp_run::epoch`
;   occulter_x : in, required, type=float
;     value of the `OCCLTR-X` FITS keyword
;   occulter_y : in, required, type=float
;     value of the `OCCLTR-Y` FITS keyword
;
; :Keywords:
;   found : out, optional, type=boolean
;     set to a named variable to retrieve whether the center was found (1B), or
;     if the default center of the image was used (0B)
;   run : in, required, type=object
;     UCoMP run object
;-
function ucomp_occulter_guess, bkg, camera_index, datetime, $
                               occulter_x, occulter_y, $
                               found=found, $
                               run=run
  compile_opt strictarr

  found = 1B

  threshold = 0.6 * median(bkg)

  ; threshold = 1.6-2.0 for 637
  ;   - RCAM: mean 3.9, median: 3.6
  ;   - TCAM: mean 3.3, median: 3.5

  ; find large connected area of values less than threshold, need about 70-80
  ; structure to remove post
  lr = label_region(morph_open(bkg lt threshold, fltarr(80, 80) + 1))

  camera_name = camera_index eq 0 ? 'rcam' : 'tcam'
  default_center_guess = run->epoch(camera_name + '_default_center_guess')

  ; assume the region in the center of the image is in the under-the-occulter
  ; region
  occulter_region = lr[default_center_guess[0], default_center_guess[1]]

  ; find the centroid of the under-the-occulter region
  ind = where(lr eq occulter_region, count)
  xy = array_indices(lr, ind)
  center_guess = reform(mean(xy, dimension=2))

  ; sanity check to make sure algorithm is not fooled too badly
  center_guess_tolerance = run->epoch('center_guess_tolerance')
  if (sqrt(total((default_center_guess - center_guess)^2)) gt center_guess_tolerance) then begin
    center_guess = default_center_guess
    found = 0B
  endif

  ; initial guess for the center of the image
  return, center_guess
end
