defmodule InventoryHubWeb.UserManagementLive do
  use InventoryHubWeb, :live_view

  alias InventoryHub.Accounts

  @impl true
  def mount(_params, _session, socket) do
    if socket.assigns.current_scope.user.role != "super_admin" do
      {:ok,
       socket
       |> put_flash(:error, "Only Super Admin can access User Management.")
       |> redirect(to: ~p"/dashboard")}
    else
      {:ok,
       socket
       |> assign(:page_title, "User Management")
       |> assign(:users, Accounts.list_users())
       |> assign(:form, nil)}
    end
  end

  @impl true
  def handle_event("new", _, socket) do
    form = to_form(%{"email" => "", "password" => "", "role" => "user"})
    {:noreply, assign(socket, form: form)}
  end

  def handle_event("cancel", _, socket) do
    {:noreply, assign(socket, form: nil)}
  end

  def handle_event("save", %{"email" => email, "password" => password, "role" => role}, socket) do
    case Accounts.create_user_with_password(%{
           "email" => email,
           "password" => password,
           "role" => role
         }) do
      {:ok, _user} ->
        {:noreply,
         socket
         |> put_flash(:info, "User created successfully.")
         |> assign(:users, Accounts.list_users())
         |> assign(:form, nil)}

      {:error, changeset} ->
        errors =
          Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
            Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
              opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
            end)
          end)

        error_msg =
          Enum.map_join(errors, ", ", fn {field, msgs} ->
            "#{field}: #{Enum.join(msgs, ", ")}"
          end)

        {:noreply, put_flash(socket, :error, "Failed to create user: #{error_msg}")}
    end
  end

  def handle_event("change_role", %{"id" => id, "role" => role}, socket) do
    if id == socket.assigns.current_scope.user.id do
      {:noreply, put_flash(socket, :error, "You cannot change your own role.")}
    else
      user = Accounts.get_user!(id)

      case Accounts.update_user_role(user, role) do
        {:ok, _user} ->
          {:noreply,
           socket
           |> put_flash(:info, "Role updated for #{user.email}.")
           |> assign(:users, Accounts.list_users())}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Failed to update role.")}
      end
    end
  end

  def handle_event("delete_user", %{"id" => id}, socket) do
    if id == socket.assigns.current_scope.user.id do
      {:noreply, put_flash(socket, :error, "You cannot delete yourself.")}
    else
      user = Accounts.get_user!(id)

      case Accounts.delete_user(user) do
        {:ok, _} ->
          {:noreply,
           socket
           |> put_flash(:info, "User #{user.email} deleted.")
           |> assign(:users, Accounts.list_users())}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Failed to delete user.")}
      end
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <div class="space-y-6">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
          <h1 class="text-3xl font-bold">User Management</h1>
          <button class="btn btn-primary" phx-click="new">
            <.icon name="hero-plus" class="size-5" /> Add User
          </button>
        </div>

        <.modal :if={@form} id="user-modal" show on_cancel={JS.push("cancel")}>
          <h3 class="text-lg font-bold mb-4">New User</h3>
          <form phx-submit="save" class="space-y-4">
            <div class="form-control">
              <label class="label"><span class="label-text">Email</span></label>
              <input
                type="email"
                name="email"
                class="input input-bordered w-full"
                required
                placeholder="user@example.com"
              />
            </div>
            <div class="form-control">
              <label class="label"><span class="label-text">Password</span></label>
              <input
                type="password"
                name="password"
                class="input input-bordered w-full"
                required
                minlength="12"
                placeholder="Min 12 characters"
              />
            </div>
            <div class="form-control">
              <label class="label"><span class="label-text">Role</span></label>
              <select name="role" class="select select-bordered w-full">
                <option value="user" selected>User</option>
                <option value="super_admin">Super Admin</option>
              </select>
            </div>
            <div class="flex justify-end gap-2 mt-6">
              <button type="button" class="btn btn-ghost" phx-click="cancel">Cancel</button>
              <button type="submit" class="btn btn-primary" phx-disable-with="Creating...">
                Create User
              </button>
            </div>
          </form>
        </.modal>

        <div class="overflow-x-auto">
          <table class="table">
            <thead>
              <tr>
                <th>Email</th>
                <th>Role</th>
                <th>Joined</th>
                <th>Actions</th>
              </tr>
            </thead>
            <tbody>
              <tr :for={user <- @users} class="hover">
                <td class="font-medium">
                  {user.email}
                  <span :if={user.id == @current_scope.user.id} class="badge badge-sm badge-outline ml-2">
                    You
                  </span>
                </td>
                <td>
                  <span class={[
                    "badge",
                    user.role == "super_admin" && "badge-primary",
                    user.role == "user" && "badge-ghost"
                  ]}>
                    {user.role}
                  </span>
                </td>
                <td>{Calendar.strftime(user.inserted_at, "%b %d, %Y")}</td>
                <td>
                  <div :if={user.id != @current_scope.user.id} class="flex gap-1">
                    <form phx-change="change_role" phx-value-id={user.id}>
                      <select
                        class="select select-bordered select-sm"
                        name="role"
                      >
                        <option value="user" selected={user.role == "user"}>User</option>
                        <option value="super_admin" selected={user.role == "super_admin"}>
                          Super Admin
                        </option>
                      </select>
                    </form>
                    <button
                      class="btn btn-ghost btn-sm text-error"
                      phx-click="delete_user"
                      phx-value-id={user.id}
                      data-confirm={"Delete user #{user.email}?"}
                    >
                      <.icon name="hero-trash-micro" class="size-4" />
                    </button>
                  </div>
                </td>
              </tr>
            </tbody>
          </table>
        </div>

        <div class="card bg-base-200">
          <div class="card-body">
            <h3 class="card-title text-sm">Role Permissions</h3>
            <div class="overflow-x-auto">
              <table class="table table-sm">
                <thead>
                  <tr>
                    <th>Permission</th>
                    <th>User</th>
                    <th>Super Admin</th>
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    <td>Add Products, Categories, Suppliers</td>
                    <td><span class="text-success">Yes</span></td>
                    <td><span class="text-success">Yes</span></td>
                  </tr>
                  <tr>
                    <td>Edit Products, Categories, Suppliers</td>
                    <td><span class="text-success">Yes</span></td>
                    <td><span class="text-success">Yes</span></td>
                  </tr>
                  <tr>
                    <td>Stock In</td>
                    <td><span class="text-success">Yes</span></td>
                    <td><span class="text-success">Yes</span></td>
                  </tr>
                  <tr>
                    <td>Delete Products, Categories, Suppliers</td>
                    <td><span class="text-error">No</span></td>
                    <td><span class="text-success">Yes</span></td>
                  </tr>
                  <tr>
                    <td>Stock Out</td>
                    <td><span class="text-error">No</span></td>
                    <td><span class="text-success">Yes</span></td>
                  </tr>
                  <tr>
                    <td>User Management</td>
                    <td><span class="text-error">No</span></td>
                    <td><span class="text-success">Yes</span></td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
