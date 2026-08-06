alias InventoryHub.Repo
alias InventoryHub.Accounts
alias InventoryHub.Inventory.{Category, Supplier, Product}

alias InventoryHub.Accounts.User

# Create demo user with password and confirmation
{:ok, user} = Accounts.register_user(%{email: "demo@inventoryhub.com"})

user
|> User.password_changeset(%{password: "password123456"})
|> Repo.update!()

user
|> User.confirm_changeset()
|> Repo.update!()

user
|> Ecto.Changeset.change(role: "super_admin")
|> Repo.update!()

IO.puts("Created demo user (super_admin): demo@inventoryhub.com / password123456")

# Categories
categories =
  Enum.map(
    [
      %{name: "Electronics", description: "Electronic devices and components"},
      %{name: "Office Supplies", description: "Pens, paper, and other office materials"},
      %{name: "Furniture", description: "Desks, chairs, and shelving"},
      %{name: "Cleaning Supplies", description: "Cleaning products and tools"},
      %{name: "Hardware", description: "Tools, fasteners, and building materials"}
    ],
    fn attrs ->
      %Category{}
      |> Category.changeset(attrs)
      |> Repo.insert!()
    end
  )

IO.puts("Created #{length(categories)} categories")

# Suppliers
suppliers =
  Enum.map(
    [
      %{name: "TechSource Inc.", contact_person: "Juan Dela Cruz", email: "juan@techsource.ph", phone: "0917-123-4567", address: "Makati City, Metro Manila"},
      %{name: "OfficeMax PH", contact_person: "Maria Santos", email: "maria@officemax.ph", phone: "0918-234-5678", address: "BGC, Taguig City"},
      %{name: "BuildRight Hardware", contact_person: "Pedro Reyes", email: "pedro@buildright.ph", phone: "0919-345-6789", address: "Quezon City, Metro Manila"}
    ],
    fn attrs ->
      %Supplier{}
      |> Supplier.changeset(attrs)
      |> Repo.insert!()
    end
  )

IO.puts("Created #{length(suppliers)} suppliers")

# Products
[electronics, office, furniture, cleaning, hardware] = categories
[techsource, officemax, buildright] = suppliers

products =
  Enum.map(
    [
      %{name: "Wireless Mouse", sku: "ELEC-001", description: "Bluetooth wireless mouse", unit_price: Decimal.new("599.00"), quantity: 45, reorder_level: 10, category_id: electronics.id, supplier_id: techsource.id},
      %{name: "USB-C Hub", sku: "ELEC-002", description: "7-in-1 USB-C Hub adapter", unit_price: Decimal.new("1299.00"), quantity: 8, reorder_level: 15, category_id: electronics.id, supplier_id: techsource.id},
      %{name: "Mechanical Keyboard", sku: "ELEC-003", description: "RGB mechanical keyboard, blue switches", unit_price: Decimal.new("2499.00"), quantity: 22, reorder_level: 10, category_id: electronics.id, supplier_id: techsource.id},
      %{name: "A4 Bond Paper (Ream)", sku: "OFF-001", description: "500 sheets, 80gsm", unit_price: Decimal.new("215.00"), quantity: 3, reorder_level: 20, category_id: office.id, supplier_id: officemax.id},
      %{name: "Ballpoint Pen (Box)", sku: "OFF-002", description: "Box of 12, black ink", unit_price: Decimal.new("120.00"), quantity: 50, reorder_level: 15, category_id: office.id, supplier_id: officemax.id},
      %{name: "Whiteboard Marker Set", sku: "OFF-003", description: "Set of 4 colors", unit_price: Decimal.new("180.00"), quantity: 5, reorder_level: 10, category_id: office.id, supplier_id: officemax.id},
      %{name: "Office Chair", sku: "FURN-001", description: "Ergonomic office chair with lumbar support", unit_price: Decimal.new("5999.00"), quantity: 12, reorder_level: 5, category_id: furniture.id, supplier_id: buildright.id},
      %{name: "Standing Desk", sku: "FURN-002", description: "Adjustable standing desk 120x60cm", unit_price: Decimal.new("12500.00"), quantity: 2, reorder_level: 3, category_id: furniture.id, supplier_id: buildright.id},
      %{name: "Floor Cleaner (Gallon)", sku: "CLEAN-001", description: "Multi-surface floor cleaner", unit_price: Decimal.new("350.00"), quantity: 18, reorder_level: 10, category_id: cleaning.id, supplier_id: officemax.id},
      %{name: "Phillips Screwdriver Set", sku: "HW-001", description: "Set of 6 sizes", unit_price: Decimal.new("450.00"), quantity: 7, reorder_level: 5, category_id: hardware.id, supplier_id: buildright.id},
    ],
    fn attrs ->
      %Product{}
      |> Product.changeset(attrs)
      |> Repo.insert!()
    end
  )

IO.puts("Created #{length(products)} products")
IO.puts("\nSeed data loaded successfully!")
IO.puts("Login with: demo@inventoryhub.com / password123456")
