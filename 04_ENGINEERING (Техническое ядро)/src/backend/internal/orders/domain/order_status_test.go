package domain

import "testing"

func TestOrderStatusIsValid(t *testing.T) {
	tests := []struct {
		name   string
		status OrderStatus
		want   bool
	}{
		{
			name:   "created",
			status: OrderStatusCreated,
			want:   true,
		},
		{
			name:   "confirmed",
			status: OrderStatusConfirmed,
			want:   true,
		},
		{
			name:   "assembling",
			status: OrderStatusAssembling,
			want:   true,
		},
		{
			name:   "ready",
			status: OrderStatusReady,
			want:   true,
		},
		{
			name:   "courier assigned",
			status: OrderStatusCourierAssigned,
			want:   true,
		},
		{
			name:   "delivering",
			status: OrderStatusDelivering,
			want:   true,
		},
		{
			name:   "delivered",
			status: OrderStatusDelivered,
			want:   true,
		},
		{
			name:   "cancelled",
			status: OrderStatusCancelled,
			want:   true,
		},
		{
			name:   "invalid",
			status: OrderStatus("invalid"),
			want:   false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.status.IsValid(); got != tt.want {
				t.Fatalf(
					"IsValid() = %v, want %v",
					got,
					tt.want,
				)
			}
		})
	}
}

func TestValidateTransition(t *testing.T) {
	tests := []struct {
		name      string
		from      OrderStatus
		to        OrderStatus
		wantError bool
	}{
		{
			name:      "created to confirmed",
			from:      OrderStatusCreated,
			to:        OrderStatusConfirmed,
			wantError: false,
		},
		{
			name:      "created to cancelled",
			from:      OrderStatusCreated,
			to:        OrderStatusCancelled,
			wantError: false,
		},
		{
			name:      "confirmed to assembling",
			from:      OrderStatusConfirmed,
			to:        OrderStatusAssembling,
			wantError: false,
		},
		{
			name:      "confirmed to cancelled",
			from:      OrderStatusConfirmed,
			to:        OrderStatusCancelled,
			wantError: false,
		},
		{
			name:      "assembling to ready",
			from:      OrderStatusAssembling,
			to:        OrderStatusReady,
			wantError: false,
		},
		{
			name:      "assembling to cancelled",
			from:      OrderStatusAssembling,
			to:        OrderStatusCancelled,
			wantError: false,
		},
		{
			name:      "ready to courier assigned",
			from:      OrderStatusReady,
			to:        OrderStatusCourierAssigned,
			wantError: false,
		},
		{
			name:      "ready to cancelled",
			from:      OrderStatusReady,
			to:        OrderStatusCancelled,
			wantError: false,
		},
		{
			name:      "courier assigned to delivering",
			from:      OrderStatusCourierAssigned,
			to:        OrderStatusDelivering,
			wantError: false,
		},
		{
			name:      "delivering to delivered",
			from:      OrderStatusDelivering,
			to:        OrderStatusDelivered,
			wantError: false,
		},
		{
			name:      "confirmed to ready",
			from:      OrderStatusConfirmed,
			to:        OrderStatusReady,
			wantError: true,
		},
		{
			name:      "ready to delivering",
			from:      OrderStatusReady,
			to:        OrderStatusDelivering,
			wantError: true,
		},
		{
			name:      "assembling to delivering",
			from:      OrderStatusAssembling,
			to:        OrderStatusDelivering,
			wantError: true,
		},
		{
			name:      "delivered to delivering",
			from:      OrderStatusDelivered,
			to:        OrderStatusDelivering,
			wantError: true,
		},
		{
			name:      "delivered to courier assigned",
			from:      OrderStatusDelivered,
			to:        OrderStatusCourierAssigned,
			wantError: true,
		},
		{
			name:      "delivered to delivered",
			from:      OrderStatusDelivered,
			to:        OrderStatusDelivered,
			wantError: true,
		},
		{
			name:      "cancelled to confirmed",
			from:      OrderStatusCancelled,
			to:        OrderStatusConfirmed,
			wantError: true,
		},
		{
			name:      "cancelled to delivered",
			from:      OrderStatusCancelled,
			to:        OrderStatusDelivered,
			wantError: true,
		},
		{
			name:      "invalid current status",
			from:      OrderStatus("invalid"),
			to:        OrderStatusReady,
			wantError: true,
		},
		{
			name:      "invalid target status",
			from:      OrderStatusReady,
			to:        OrderStatus("invalid"),
			wantError: true,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			err := ValidateTransition(
				tt.from,
				tt.to,
			)

			if tt.wantError && err == nil {
				t.Fatal(
					"ValidateTransition() expected error, got nil",
				)
			}

			if !tt.wantError && err != nil {
				t.Fatalf(
					"ValidateTransition() unexpected error: %v",
					err,
				)
			}
		})
	}
}

func TestCanRoleTransition(t *testing.T) {
	tests := []struct {
		name string
		role ActorRole
		from OrderStatus
		to   OrderStatus
		want bool
	}{
		// Picker.

		{
			name: "picker confirmed to assembling",
			role: ActorRolePicker,
			from: OrderStatusConfirmed,
			to:   OrderStatusAssembling,
			want: true,
		},
		{
			name: "picker assembling to ready",
			role: ActorRolePicker,
			from: OrderStatusAssembling,
			to:   OrderStatusReady,
			want: true,
		},
		{
			name: "picker ready to cancelled",
			role: ActorRolePicker,
			from: OrderStatusReady,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "picker ready to delivering",
			role: ActorRolePicker,
			from: OrderStatusReady,
			to:   OrderStatusDelivering,
			want: false,
		},
		{
			name: "picker delivered to cancelled",
			role: ActorRolePicker,
			from: OrderStatusDelivered,
			to:   OrderStatusCancelled,
			want: false,
		},

		// Courier.

		{
			name: "courier ready to courier assigned",
			role: ActorRoleCourier,
			from: OrderStatusReady,
			to:   OrderStatusCourierAssigned,
			want: true,
		},
		{
			name: "courier courier assigned to delivering",
			role: ActorRoleCourier,
			from: OrderStatusCourierAssigned,
			to:   OrderStatusDelivering,
			want: true,
		},
		{
			name: "courier delivering to delivered",
			role: ActorRoleCourier,
			from: OrderStatusDelivering,
			to:   OrderStatusDelivered,
			want: true,
		},
		{
			name: "courier ready to delivering",
			role: ActorRoleCourier,
			from: OrderStatusReady,
			to:   OrderStatusDelivering,
			want: false,
		},
		{
			name: "courier delivered to delivered",
			role: ActorRoleCourier,
			from: OrderStatusDelivered,
			to:   OrderStatusDelivered,
			want: false,
		},

		// Customer.

		{
			name: "customer created to cancelled",
			role: ActorRoleCustomer,
			from: OrderStatusCreated,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "customer confirmed to cancelled",
			role: ActorRoleCustomer,
			from: OrderStatusConfirmed,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "customer assembling to cancelled",
			role: ActorRoleCustomer,
			from: OrderStatusAssembling,
			to:   OrderStatusCancelled,
			want: false,
		},
		{
			name: "customer delivered to cancelled",
			role: ActorRoleCustomer,
			from: OrderStatusDelivered,
			to:   OrderStatusCancelled,
			want: false,
		},
		{
			name: "customer confirmed to assembling",
			role: ActorRoleCustomer,
			from: OrderStatusConfirmed,
			to:   OrderStatusAssembling,
			want: false,
		},

		// Admin.

		{
			name: "admin created to cancelled",
			role: ActorRoleAdmin,
			from: OrderStatusCreated,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "admin confirmed to cancelled",
			role: ActorRoleAdmin,
			from: OrderStatusConfirmed,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "admin assembling to cancelled",
			role: ActorRoleAdmin,
			from: OrderStatusAssembling,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "admin ready to cancelled",
			role: ActorRoleAdmin,
			from: OrderStatusReady,
			to:   OrderStatusCancelled,
			want: true,
		},
		{
			name: "admin delivered to cancelled",
			role: ActorRoleAdmin,
			from: OrderStatusDelivered,
			to:   OrderStatusCancelled,
			want: false,
		},

		// System.

		{
			name: "system confirmed to assembling",
			role: ActorRoleSystem,
			from: OrderStatusConfirmed,
			to:   OrderStatusAssembling,
			want: true,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := CanRoleTransition(
				tt.role,
				tt.from,
				tt.to,
			)

			if got != tt.want {
				t.Fatalf(
					"CanRoleTransition() = %v, want %v",
					got,
					tt.want,
				)
			}
		})
	}
}

func TestValidateRoleTransition(t *testing.T) {
	tests := []struct {
		name      string
		role      ActorRole
		from      OrderStatus
		to        OrderStatus
		wantError bool
	}{
		{
			name:      "picker valid",
			role:      ActorRolePicker,
			from:      OrderStatusConfirmed,
			to:        OrderStatusAssembling,
			wantError: false,
		},
		{
			name:      "picker invalid",
			role:      ActorRolePicker,
			from:      OrderStatusReady,
			to:        OrderStatusDelivering,
			wantError: true,
		},
		{
			name:      "courier valid",
			role:      ActorRoleCourier,
			from:      OrderStatusDelivering,
			to:        OrderStatusDelivered,
			wantError: false,
		},
		{
			name:      "courier invalid",
			role:      ActorRoleCourier,
			from:      OrderStatusReady,
			to:        OrderStatusDelivering,
			wantError: true,
		},
		{
			name:      "customer cancel confirmed",
			role:      ActorRoleCustomer,
			from:      OrderStatusConfirmed,
			to:        OrderStatusCancelled,
			wantError: false,
		},
		{
			name:      "customer cannot assemble",
			role:      ActorRoleCustomer,
			from:      OrderStatusConfirmed,
			to:        OrderStatusAssembling,
			wantError: true,
		},
		{
			name:      "admin can cancel ready",
			role:      ActorRoleAdmin,
			from:      OrderStatusReady,
			to:        OrderStatusCancelled,
			wantError: false,
		},
		{
			name:      "admin cannot cancel delivered",
			role:      ActorRoleAdmin,
			from:      OrderStatusDelivered,
			to:        OrderStatusCancelled,
			wantError: true,
		},
		{
			name:      "invalid role",
			role:      ActorRole("hacker"),
			from:      OrderStatusConfirmed,
			to:        OrderStatusAssembling,
			wantError: true,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			err := ValidateRoleTransition(
				tt.role,
				tt.from,
				tt.to,
			)

			if tt.wantError && err == nil {
				t.Fatal(
					"ValidateRoleTransition() expected error, got nil",
				)
			}

			if !tt.wantError && err != nil {
				t.Fatalf(
					"ValidateRoleTransition() unexpected error: %v",
					err,
				)
			}
		})
	}
}
