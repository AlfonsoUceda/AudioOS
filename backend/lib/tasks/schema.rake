# PostgreSQL describes the same `IN (...)` rule in two ways: one right after a migration creates it,
# and another once the database was made from db/schema.rb. This always writes the second, so that a
# migration changes only its own lines.
Rake::Task["db:schema:dump"].enhance do
  file = Rails.root.join("db/schema.rb")
  schema = file.read
  stable = schema
    .gsub(/ARRAY\[([^\]]*)\]::text\[\]/) { "ARRAY[#{$1.gsub("::character varying", "::character varying::text")}]" }
    .gsub(/\(ARRAY\[([^\]]*)\]\)::text\[\]/) { "ARRAY[#{$1.gsub(/'[^']*'::character varying/) { "(#{_1})::text" }}]" }
  file.write(stable) unless stable == schema
end
