; docformat = 'rst'

function ucomp_gauss_fit_ut::test_3term
  compile_opt strictarr

  ; z = (x - a[1]) / a[2]
  ; f(x) = a[0] * exp(- z^2/2)

  nx = 4
  ny = 4
  n_wavelengths = 5

  a = [40.0, 1074.7, 1.0]
  n_coeffs = n_elements(a)

  noise_tolerance = 0.0001
  noise = 2.0 * noise_tolerance * (randomu(seed, nx, ny, n_coeffs) - 0.5)
  coeffs = rebin(reform(a, 1, 1, n_coeffs), nx, ny, n_coeffs) + noise

  wavelengths = [1074.500, 1074.590, 1074.700, 1074.810, 1074.900]
  n_wavelengths = n_elements(wavelengths)
  wavelengths = rebin(reform(wavelengths, 1, 1, n_wavelengths), nx, ny, n_wavelengths)
  center_wavelength = 1074.700

  z = (wavelengths - rebin(reform(coeffs[*, *, 1], nx, ny, 1), nx, ny, n_wavelengths)) / rebin(reform(coeffs[*, *, 2], nx, ny, 1), nx, ny, n_wavelengths)
  f = rebin(reform(coeffs[*, *, 0], nx, ny, 1), nx, ny, n_wavelengths) * exp(- z^2 / 2.0)

  estimates_peak_intensity = center_wavelength
  estimates_xpeak = a[0]
  estimates_line_width = a[2]

  ucomp_gauss_fit, f, $
                   wavelengths, $
                   center_wavelength, $
                   estimates_peak_intensity=estimates_peak_intensity, $
                   estimates_xpeak=estimates_xpeak, $
                   estimates_line_width=estimates_line_width, $
                   min_threshold=0.1, $
                   max_threshold=100.0, $
                   coefficients=coefficients

  diff = abs(total(coeffs[*, *, [1, 0, 2]] - coefficients, /preserve_type))
  assert, diff lt 0.001, 'difference too high: %0.7f', diff

  return, 1
end


function ucomp_gauss_fit_ut::init, _extra=e
  compile_opt strictarr

  if (~self->UCoMPutTestCase::init(_extra=e)) then return, 0

  self->addTestingRoutine, ['ucomp_gauss_fit']
  

  return, 1
end


pro ucomp_gauss_fit_ut__define
  compile_opt strictarr

  define = {ucomp_gauss_fit_ut, inherits UCoMPutTestCase}
end
