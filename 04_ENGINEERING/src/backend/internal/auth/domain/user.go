package domain

type UserRole string

const (
	UserRoleCustomer UserRole = "customer"
	UserRolePicker   UserRole = "picker"
	UserRoleCourier  UserRole = "courier"
	UserRoleAdmin    UserRole = "admin"
)

type User struct {
	ID              string   `json:"id"`
	Phone           string   `json:"phone"`
	Name            string   `json:"name"`
	Role            UserRole `json:"role"`
	IsActive        bool     `json:"is_active"`
	HomeDarkStoreID *string  `json:"home_dark_store_id,omitempty"`
}

type UpsertStaffRequest struct {
	Phone           string   `json:"phone"`
	Name            string   `json:"name"`
	Role            UserRole `json:"role"`
	IsActive        bool     `json:"is_active"`
	HomeDarkStoreID *string  `json:"home_dark_store_id,omitempty"`
}

func (r UserRole) IsValid() bool {
	switch r {
	case UserRoleCustomer, UserRolePicker, UserRoleCourier, UserRoleAdmin:
		return true
	default:
		return false
	}
}

func (r UserRole) String() string {
	return string(r)
}
