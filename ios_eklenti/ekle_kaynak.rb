# Statik baglanan reklam SDK'sinin kaynak paketlerini (gizlilik bildirimi dahil) uygulama hedefine ekler.
# Kullanim: ruby ekle_kaynak.rb Proje.xcodeproj paket1.bundle paket2.bundle ...
require 'xcodeproj'
proj = Xcodeproj::Project.open(ARGV[0])
target = proj.targets.find { |t| t.product_type == 'com.apple.product-type.application' } || proj.targets.first
ARGV[1..].each do |b|
  ref = proj.main_group.new_file(File.expand_path(b))
  target.resources_build_phase.add_file_reference(ref, true)
  puts "Eklendi: #{b}"
end
proj.save
