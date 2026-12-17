# Run after jekyll build with bundle exec ruby _scripts/check_site.rb [destination]
require 'json'
require 'nokogiri'
require 'uri'

Dir.chdir(ARGV.fetch(0, '_site'))
feed = Nokogiri::XML(File.read('feed.xml')) { |config| config.strict }
sitemap = Nokogiri::XML(File.read('sitemap.xml')) { |config| config.strict }
home = URI(feed.at_xpath('/rss/channel/link').text)
pages = Dir['**/*.html'].to_h do |path|
  [path, Nokogiri::HTML(File.read(path), nil, 'UTF-8')]
end
errors = []
check = lambda do |source, href|
  base = URI.join(home, source)
  target = URI.join(base, href)
  next unless target.host == home.host

  path = URI::DEFAULT_PARSER.unescape(target.path.delete_prefix(home.path))
  path += 'index.html' if path.empty? || path.end_with?('/')
  unless target.path.start_with?(home.path) && File.file?(path)
    errors << "#{source} links to missing file #{href}"
    next
  end
  if target.fragment && pages.key?(path)
    id = URI::DEFAULT_PARSER.unescape(target.fragment)
    errors << "#{source} links to missing section #{href}" unless pages[path].at_xpath('//*[@id=$id]', nil, id: id)
  end
end

pages.each do |path, page|
  page.css('[href], [src]').each { |node| check.call(path, node['href'] || node['src']) }
end
feed.xpath('//item/link').each { |link| check.call('feed.xml', link.text) }
sitemap.remove_namespaces!.xpath('//loc').each { |loc| check.call('sitemap.xml', loc.text) }
index = JSON.parse(File.read('search.json'))
index.each { |entry| check.call('search.json', entry.fetch('url')) }
errors << 'No articles in RSS' if feed.xpath('//item').empty?
errors << 'Empty search index' if index.empty?
errors << 'Duplicate search URLs' if index.uniq { |entry| entry['url'] }.size != index.size
abort errors.uniq.join("\n") unless errors.empty?
puts "Checked #{pages.size} HTML files, #{index.size} search results, RSS and sitemap."
