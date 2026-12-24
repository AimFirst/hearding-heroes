#!/usr/bin/env ruby
# frozen_string_literal: true

# Generates cross-platform app icons and favicons for Herding Heroes from
# assets/icon/app_icon_master.png using macOS-native AppKit / CoreGraphics
# (via osascript JXA) and Ruby binary packing for multi-resolution .ico files.
#
# Zero third-party packages required.

require 'fileutils'
require 'json'
require 'open3'
require 'tmpdir'

ROOT = File.expand_path('../..', __dir__)
MASTER_PNG = File.join(ROOT, 'assets/icon/app_icon_master.png')
MACOS_MASTER_PNG = File.join(ROOT, 'assets/icon/app_icon_macos_master.png')
PLAY_STORE_PNG = File.join(ROOT, 'assets/icon/play_store_512.png')

JXA_RENDERER = <<~'JS'
  ObjC.import('Foundation');
  ObjC.import('AppKit');

  function isMissing(x) {
    return !x || (typeof x.isNil === 'function' && x.isNil());
  }

  function loadImage(srcPath) {
    var img = $.NSImage.alloc.initWithContentsOfFile(srcPath);
    if (isMissing(img)) {
      throw new Error('Failed to load source image: ' + srcPath);
    }
    return img;
  }

  function writeRoundedPng(srcImg, dstPath, size, insetRatio, radiusRatio, shadow) {
    var rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
      null,
      size,
      size,
      8,
      4,
      true,
      false,
      $.NSCalibratedRGBColorSpace,
      0,
      0
    );
    rep.size = $.NSMakeSize(size, size);

    var nsCtx = $.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep);
    $.NSGraphicsContext.saveGraphicsState;
    $.NSGraphicsContext.setCurrentContext(nsCtx);
    nsCtx.imageInterpolation = $.NSImageInterpolationHigh;

    $.NSColor.clearColor.set;
    $.NSRectFill($.NSMakeRect(0, 0, size, size));

    var inset = size * insetRatio;
    var rectSize = size - inset * 2.0;
    var radius = rectSize * radiusRatio;
    var rect = $.NSMakeRect(inset, inset, rectSize, rectSize);
    var clipPath = $.NSBezierPath.bezierPathWithRoundedRectXRadiusYRadius(rect, radius, radius);

    if (shadow) {
      $.NSGraphicsContext.saveGraphicsState;
      var sh = $.NSShadow.alloc.init;
      sh.shadowColor = $.NSColor.colorWithCalibratedWhiteAlpha(0.0, 0.28);
      sh.shadowOffset = $.NSMakeSize(0, -(size * 0.012));
      sh.shadowBlurRadius = size * 0.025;
      sh.set;
      $.NSColor.blackColor.setFill;
      clipPath.fill;
      $.NSGraphicsContext.restoreGraphicsState;
    }

    $.NSGraphicsContext.saveGraphicsState;
    clipPath.addClip;
    var srcSize = srcImg.size;
    srcImg.drawInRectFromRectOperationFraction(
      rect,
      $.NSMakeRect(0, 0, srcSize.width, srcSize.height),
      $.NSCompositingOperationSourceOver,
      1.0
    );
    $.NSGraphicsContext.restoreGraphicsState;

    $.NSGraphicsContext.restoreGraphicsState;

    var pngData = rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $({}));
    if (!pngData || pngData.isNil() || !pngData.writeToFileAtomically(dstPath, true)) {
      throw new Error('Failed to write rounded PNG: ' + dstPath);
    }
  }

  function writeRgbaResizePng(srcImg, dstPath, size) {
    var rep = $.NSBitmapImageRep.alloc.initWithBitmapDataPlanesPixelsWidePixelsHighBitsPerSampleSamplesPerPixelHasAlphaIsPlanarColorSpaceNameBytesPerRowBitsPerPixel(
      null,
      size,
      size,
      8,
      4,
      true,
      false,
      $.NSCalibratedRGBColorSpace,
      0,
      0
    );
    rep.size = $.NSMakeSize(size, size);

    var nsCtx = $.NSGraphicsContext.graphicsContextWithBitmapImageRep(rep);
    $.NSGraphicsContext.saveGraphicsState;
    $.NSGraphicsContext.setCurrentContext(nsCtx);
    nsCtx.imageInterpolation = $.NSImageInterpolationHigh;

    $.NSColor.clearColor.set;
    $.NSRectFill($.NSMakeRect(0, 0, size, size));

    var srcSize = srcImg.size;
    srcImg.drawInRectFromRectOperationFraction(
      $.NSMakeRect(0, 0, size, size),
      $.NSMakeRect(0, 0, srcSize.width, srcSize.height),
      $.NSCompositingOperationSourceOver,
      1.0
    );

    $.NSGraphicsContext.restoreGraphicsState;

    var pngData = rep.representationUsingTypeProperties($.NSBitmapImageFileTypePNG, $({}));
    if (!pngData || pngData.isNil() || !pngData.writeToFileAtomically(dstPath, true)) {
      throw new Error('Failed to write resized PNG: ' + dstPath);
    }
  }

  function run(argv) {
    var specPath = argv[0];
    var err = Ref();
    var jsonStr = $.NSString.stringWithContentsOfFileEncodingError(specPath, $.NSUTF8StringEncoding, err);
    if (!jsonStr || jsonStr.isNil()) {
      throw new Error('Failed to read job spec: ' + specPath);
    }
    var jobs = JSON.parse(ObjC.unwrap(jsonStr));
    var imageCache = {};

    for (var i = 0; i < jobs.length; i++) {
      var job = jobs[i];
      if (!imageCache[job.src]) {
        imageCache[job.src] = loadImage(job.src);
      }
      var srcImg = imageCache[job.src];
      if (job.mode === 'rounded') {
        writeRoundedPng(srcImg, job.dst, job.size, job.insetRatio, job.radiusRatio, !!job.shadow);
      } else if (job.mode === 'rgba_resize') {
        writeRgbaResizePng(srcImg, job.dst, job.size);
      } else {
        throw new Error('Unknown render mode: ' + job.mode);
      }
    }
    return 'Rendered ' + jobs.length + ' PNG outputs.';
  }
JS

def verify_master_opaque!
  stdout, stderr, status = Open3.capture3('sips', '-g', 'hasAlpha', MASTER_PNG)
  unless status.success?
    warn stderr unless stderr.empty?
    abort "Failed to inspect master icon with sips: #{MASTER_PNG}"
  end
  unless stdout.match?(/hasAlpha:\s*no\b/)
    abort "Master icon #{MASTER_PNG} must be opaque (hasAlpha: no). Got:\n#{stdout}"
  end
end

def render_opaque_png(src, dst, size)
  FileUtils.mkdir_p(File.dirname(dst))
  stdout, stderr, status = Open3.capture3(
    'sips', '-s', 'format', 'png', '-z', size.to_s, size.to_s, src, '--out', dst
  )
  return if status.success?

  warn "sips stdout:\n#{stdout}" unless stdout.empty?
  warn "sips stderr:\n#{stderr}" unless stderr.empty?
  raise "Failed to render opaque PNG (#{size}x#{size}): #{dst}"
end

def run_jxa_jobs(jobs)
  return if jobs.empty?

  jobs.each do |job|
    FileUtils.mkdir_p(File.dirname(job[:dst]))
  end

  Dir.mktmpdir('hh_icons_') do |dir|
    script_path = File.join(dir, 'render.js')
    spec_path = File.join(dir, 'jobs.json')
    File.write(script_path, JXA_RENDERER)
    File.write(spec_path, JSON.generate(jobs))

    stdout, stderr, status = Open3.capture3('osascript', '-l', 'JavaScript', script_path, spec_path)
    unless status.success?
      warn "osascript stdout:\n#{stdout}" unless stdout.empty?
      warn "osascript stderr:\n#{stderr}" unless stderr.empty?
      raise "Icon rendering failed with exit code #{status.exitstatus}"
    end
    puts stdout.strip unless stdout.strip.empty?
  end
end

# Packs PNG-encoded square frames into a standards-compliant 32-bit .ico file.
def pack_ico(entries, dst_path)
  FileUtils.mkdir_p(File.dirname(dst_path))
  count = entries.length
  # ICONDIR: reserved(0), type(1 = icon), count
  header = [0, 1, count].pack('vvv')

  offset = 6 + (16 * count)
  directory = +''
  payload = +''

  entries.each do |entry|
    size = entry[:size]
    bytes = entry[:bytes]
    dim = size >= 256 ? 0 : size
    # ICONDIRENTRY: width, height, color_count, reserved, planes, bpp, bytes_in_res, image_offset
    directory << [dim, dim, 0, 0, 1, 32, bytes.bytesize, offset].pack('CCCCvvVV')
    payload << bytes
    offset += bytes.bytesize
  end

  File.binwrite(dst_path, header + directory + payload)
  puts "Wrote ICO (#{count} frames, #{(header.bytesize + directory.bytesize + payload.bytesize)} bytes): #{dst_path.sub("#{ROOT}/", '')}"
end

def main
  unless File.exist?(MASTER_PNG)
    abort "Master icon not found at #{MASTER_PNG}"
  end
  verify_master_opaque!

  # Phase 1: Render macOS HIG master (1024x1024 squircle with soft drop shadow)
  # and Google Play 512x512 opaque store icon + all iOS/Android/Linux/Web PNGs.
  opaque_jobs = []
  jxa_jobs = []

  # Master / Store outputs
  jxa_jobs << {
    mode: 'rounded',
    src: MASTER_PNG,
    dst: MACOS_MASTER_PNG,
    size: 1024,
    insetRatio: 100.0 / 1024.0,
    radiusRatio: 0.2237,
    shadow: true
  }
  opaque_jobs << { src: MASTER_PNG, dst: PLAY_STORE_PNG, size: 512 }

  # iOS AppIcon.appiconset — ALL opaque (hasAlpha: no for ITMS-90717 compliance)
  ios_dir = File.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
  ios_icons = {
    'Icon-App-20x20@1x.png' => 20,
    'Icon-App-20x20@2x.png' => 40,
    'Icon-App-20x20@3x.png' => 60,
    'Icon-App-29x29@1x.png' => 29,
    'Icon-App-29x29@2x.png' => 58,
    'Icon-App-29x29@3x.png' => 87,
    'Icon-App-40x40@1x.png' => 40,
    'Icon-App-40x40@2x.png' => 80,
    'Icon-App-40x40@3x.png' => 120,
    'Icon-App-60x60@2x.png' => 120,
    'Icon-App-60x60@3x.png' => 180,
    'Icon-App-76x76@1x.png' => 76,
    'Icon-App-76x76@2x.png' => 152,
    'Icon-App-83.5x83.5@2x.png' => 167,
    'Icon-App-1024x1024@1x.png' => 1024
  }
  ios_icons.each do |filename, size|
    opaque_jobs << { src: MASTER_PNG, dst: File.join(ios_dir, filename), size: size }
  end

  # Android legacy rounded-square launcher PNGs & adaptive foreground PNGs
  android_res = File.join(ROOT, 'android/app/src/main/res')
  {
    'mipmap-mdpi' => [48, 108],
    'mipmap-hdpi' => [72, 162],
    'mipmap-xhdpi' => [96, 216],
    'mipmap-xxhdpi' => [144, 324],
    'mipmap-xxxhdpi' => [192, 432]
  }.each do |density, (legacy_size, fg_size)|
    jxa_jobs << {
      mode: 'rounded',
      src: MASTER_PNG,
      dst: File.join(android_res, density, 'ic_launcher.png'),
      size: legacy_size,
      insetRatio: 0.04,
      radiusRatio: 0.22,
      shadow: false
    }
    opaque_jobs << {
      src: MASTER_PNG,
      dst: File.join(android_res, density, 'ic_launcher_foreground.png'),
      size: fg_size
    }
  end

  # Linux GTK window / bundle icon
  jxa_jobs << {
    mode: 'rounded',
    src: MASTER_PNG,
    dst: File.join(ROOT, 'linux/runner/resources/app_icon.png'),
    size: 512,
    insetRatio: 0.04,
    radiusRatio: 0.22,
    shadow: false
  }

  # Web & PWA icons
  jxa_jobs << {
    mode: 'rounded',
    src: MASTER_PNG,
    dst: File.join(ROOT, 'web/favicon.png'),
    size: 32,
    insetRatio: 0.04,
    radiusRatio: 0.22,
    shadow: false
  }
  jxa_jobs << {
    mode: 'rounded',
    src: MASTER_PNG,
    dst: File.join(ROOT, 'web/icons/Icon-192.png'),
    size: 192,
    insetRatio: 0.04,
    radiusRatio: 0.22,
    shadow: false
  }
  jxa_jobs << {
    mode: 'rounded',
    src: MASTER_PNG,
    dst: File.join(ROOT, 'web/icons/Icon-512.png'),
    size: 512,
    insetRatio: 0.04,
    radiusRatio: 0.22,
    shadow: false
  }
  opaque_jobs << { src: MASTER_PNG, dst: File.join(ROOT, 'web/icons/Icon-maskable-192.png'), size: 192 }
  opaque_jobs << { src: MASTER_PNG, dst: File.join(ROOT, 'web/icons/Icon-maskable-512.png'), size: 512 }
  opaque_jobs << { src: MASTER_PNG, dst: File.join(ROOT, 'web/icons/apple-touch-icon.png'), size: 180 }

  opaque_jobs.each { |job| render_opaque_png(job[:src], job[:dst], job[:size]) }
  puts "Rendered #{opaque_jobs.length} opaque PNG outputs via sips."

  run_jxa_jobs(jxa_jobs)

  # Phase 2: Derive macOS sizes from MACOS_MASTER_PNG + render temp ICO frame PNGs
  macos_dir = File.join(ROOT, 'macos/Runner/Assets.xcassets/AppIcon.appiconset')
  macos_sizes = [16, 32, 64, 128, 256, 512, 1024]

  Dir.mktmpdir('hh_ico_') do |ico_dir|
    phase2_jobs = macos_sizes.map do |size|
      {
        mode: 'rgba_resize',
        src: MACOS_MASTER_PNG,
        dst: File.join(macos_dir, "app_icon_#{size}.png"),
        size: size
      }
    end

    ico_sizes = [16, 24, 32, 48, 64, 128, 256]
    ico_sizes.each do |size|
      phase2_jobs << {
        mode: 'rounded',
        src: MASTER_PNG,
        dst: File.join(ico_dir, "ico_#{size}.png"),
        size: size,
        insetRatio: 0.04,
        radiusRatio: 0.22,
        shadow: false
      }
    end

    run_jxa_jobs(phase2_jobs)

    win_entries = ico_sizes.map do |size|
      { size: size, bytes: File.binread(File.join(ico_dir, "ico_#{size}.png")) }
    end
    pack_ico(win_entries, File.join(ROOT, 'windows/runner/resources/app_icon.ico'))

    web_entries = [16, 32, 48].map do |size|
      { size: size, bytes: File.binread(File.join(ico_dir, "ico_#{size}.png")) }
    end
    pack_ico(web_entries, File.join(ROOT, 'web/favicon.ico'))
  end

  puts 'All cross-platform app icons generated successfully.'
end

main if __FILE__ == $PROGRAM_NAME
