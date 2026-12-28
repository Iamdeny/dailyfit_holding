package domain

import "fmt"

type OrderStatus string

const (
	OrderStatusCreated         OrderStatus = "created"
	OrderStatusAwaitingPayment OrderStatus = "awaiting_payment"
	OrderStatusConfirmed       OrderStatus = "confirmed"
	OrderStatusAssembling      OrderStatus = "assembling"
	OrderStatusReady           OrderStatus = "ready"
	OrderStatusCourierAssigned OrderStatus = "courier_assigned"
	OrderStatusDelivering      OrderStatus = "delivering"
	OrderStatusDelivered       OrderStatus = "delivered"
	OrderStatusCancelled       OrderStatus = "cancelled"
)

func (s OrderStatus) String() string {
	return string(s)
}

func (s OrderStatus) IsValid() bool {
	switch s {
	case OrderStatusCreated,
		OrderStatusAwaitingPayment,
		OrderStatusConfirmed,
		OrderStatusAssembling,
		OrderStatusReady,
		OrderStatusCourierAssigned,
		OrderStatusDelivering,
		OrderStatusDelivered,
		OrderStatusCancelled:
		return true
	default:
		return false
	}
}

func (from OrderStatus) CanTransition(to OrderStatus) bool {
	switch from {
	case OrderStatusCreated, OrderStatusAwaitingPayment:
		return to == OrderStatusConfirmed ||
			to == OrderStatusCancelled

	case OrderStatusConfirmed:
		return to == OrderStatusAssembling ||
			to == OrderStatusCancelled

	case OrderStatusAssembling:
		return to == OrderStatusReady ||
			to == OrderStatusCancelled

	case OrderStatusReady:
		return to == OrderStatusCourierAssigned ||
			to == OrderStatusCancelled

	case OrderStatusCourierAssigned:
		return to == OrderStatusDelivering

	case OrderStatusDelivering:
		return to == OrderStatusDelivered

	case OrderStatusDelivered,
		OrderStatusCancelled:
		return false

	default:
		return false
	}
}

func ValidateTransition(
	from OrderStatus,
	to OrderStatus,
) error {
	if !from.IsValid() {
		return fmt.Errorf(
			"invalid current order status: %s",
			from,
		)
	}

	if !to.IsValid() {
		return fmt.Errorf(
			"invalid target order status: %s",
			to,
		)
	}

	if from == to {
		return fmt.Errorf(
			"order already in status %s",
			from,
		)
	}

	if !from.CanTransition(to) {
		return fmt.Errorf(
			"invalid order transition: %s -> %s",
			from,
			to,
		)
	}

	return nil
}

type ActorRole string

const (
	ActorRoleCustomer ActorRole = "customer"
	ActorRolePicker   ActorRole = "picker"
	ActorRoleCourier  ActorRole = "courier"
	ActorRoleAdmin    ActorRole = "admin"
	ActorRoleSystem   ActorRole = "system"
)

func (r ActorRole) String() string {
	return string(r)
}

func (r ActorRole) IsValid() bool {
	switch r {
	case ActorRoleCustomer,
		ActorRolePicker,
		ActorRoleCourier,
		ActorRoleAdmin,
		ActorRoleSystem:
		return true
	default:
		return false
	}
}

func CanRoleTransition(
	role ActorRole,
	from OrderStatus,
	to OrderStatus,
) bool {
	if !role.IsValid() {
		return false
	}

	switch role {
	case ActorRoleCustomer:
		// Customer can only cancel their own order.
		return to == OrderStatusCancelled &&
			(from == OrderStatusCreated ||
				from == OrderStatusAwaitingPayment ||
				from == OrderStatusConfirmed)

	case ActorRolePicker:
		return (from == OrderStatusConfirmed &&
			to == OrderStatusAssembling) ||
			(from == OrderStatusAssembling &&
				to == OrderStatusReady) ||
			(from == OrderStatusReady &&
				to == OrderStatusCancelled)

	case ActorRoleCourier:
		return (from == OrderStatusReady &&
			to == OrderStatusCourierAssigned) ||
			(from == OrderStatusCourierAssigned &&
				to == OrderStatusDelivering) ||
			(from == OrderStatusDelivering &&
				to == OrderStatusDelivered)

	case ActorRoleAdmin:
		if from == OrderStatusDelivered || from == OrderStatusCancelled {
			return false
		}
		if to == OrderStatusCancelled {
			return from == OrderStatusCreated ||
				from == OrderStatusAwaitingPayment ||
				from == OrderStatusConfirmed ||
				from == OrderStatusAssembling ||
				from == OrderStatusReady
		}
		return to != OrderStatusCreated && to != OrderStatusAwaitingPayment

	case ActorRoleSystem:
		return true

	default:
		return false
	}
}

func ValidateRoleTransition(
	role ActorRole,
	from OrderStatus,
	to OrderStatus,
) error {
	if !role.IsValid() {
		return fmt.Errorf(
			"invalid actor role: %s",
			role,
		)
	}

	if !from.IsValid() {
		return fmt.Errorf(
			"invalid current order status: %s",
			from,
		)
	}

	if !to.IsValid() {
		return fmt.Errorf(
			"invalid target order status: %s",
			to,
		)
	}

	if from == to {
		return fmt.Errorf(
			"already in status %s",
			from,
		)
	}

	if !CanRoleTransition(
		role,
		from,
		to,
	) {
		return fmt.Errorf(
			"cannot perform transition %s -> %s as %s",
			from,
			to,
			role,
		)
	}

	return nil
}
