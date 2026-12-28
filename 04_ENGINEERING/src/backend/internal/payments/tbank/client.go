package tbank

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"net/http"
	"sort"
	"strconv"
	"time"
)

const apiBase = "https://securepay.tinkoff.ru/v2"


type ReceiptItem struct {
	Name            string  `json:"Name"`
	Price           int64   `json:"Price"`
	Quantity        float64 `json:"Quantity"`
	Amount          int64   `json:"Amount"`
	Tax             string  `json:"Tax"`
	PaymentMethod   string  `json:"PaymentMethod"`
	PaymentObject   string  `json:"PaymentObject"`
	MeasurementUnit string  `json:"MeasurementUnit,omitempty"`
}

type Receipt struct {
	FfdVersion string        `json:"FfdVersion,omitempty"`
	Phone      string        `json:"Phone,omitempty"`
	Email      string        `json:"Email,omitempty"`
	Taxation   string        `json:"Taxation"`
	Items      []ReceiptItem `json:"Items"`
}

type OrderReceiptLine struct {
	Name        string
	UnitPrice   float64
	Quantity    int
	TotalAmount float64
}

type Client struct {
	mode        string
	terminalKey string
	password    string
	taxation    string
	publicURL   string
	httpClient  *http.Client
}

func NewClient(mode, terminalKey, password, taxation, publicURL string) *Client {
	if mode == "" {
		mode = "mock"
	}
	if taxation == "" {
		taxation = "usn_income"
	}
	return &Client{
		mode:        mode,
		terminalKey: terminalKey,
		password:    password,
		taxation:    taxation,
		publicURL:   publicURL,
		httpClient:  &http.Client{Timeout: 15 * time.Second},
	}
}

func (c *Client) IsMock() bool {
	return c.mode != "tbank" || c.terminalKey == "" || c.password == ""
}

func (c *Client) effectiveTaxation() string {
	if c.taxation != "" {
		return c.taxation
	}
	return "usn_income"
}

func (c *Client) BuildReceipt(customerPhone string, items []ReceiptItem, isFinalCapture bool) *Receipt {
	if len(items) == 0 {
		return nil
	}
	payMethod := "full_prepayment"
	if isFinalCapture {
		payMethod = "full_payment"
	}
	built := make([]ReceiptItem, 0, len(items))
	for _, it := range items {
		tax := it.Tax
		if tax == "" {
			tax = "none"
		}
		unit := it.MeasurementUnit
		if unit == "" {
			unit = "pc"
		}
		built = append(built, ReceiptItem{
			Name:            it.Name,
			Price:           it.Price,
			Quantity:        it.Quantity,
			Amount:          it.Amount,
			Tax:             tax,
			PaymentMethod:   payMethod,
			PaymentObject:   "commodity",
			MeasurementUnit: unit,
		})
	}
	phone := customerPhone
	if phone == "" {
		phone = "+79000000000"
	}
	return &Receipt{
		FfdVersion: "1.2",
		Phone:      phone,
		Taxation:   c.effectiveTaxation(),
		Items:      built,
	}
}

func (c *Client) ensureReceipt(receipt *Receipt, description string, amountKopecks int64, isFinalCapture bool) *Receipt {
	taxation := c.effectiveTaxation()
	if receipt != nil && len(receipt.Items) > 0 {
		if receipt.FfdVersion == "" {
			receipt.FfdVersion = "1.2"
		}
		if receipt.Taxation == "" {
			receipt.Taxation = taxation
		}
		if receipt.Phone == "" && receipt.Email == "" {
			receipt.Phone = "+79000000000"
		}
		for i := range receipt.Items {
			if receipt.Items[i].MeasurementUnit == "" {
				receipt.Items[i].MeasurementUnit = "pc"
			}
			if receipt.Items[i].Tax == "" {
				receipt.Items[i].Tax = "none"
			}
		}
		return receipt
	}

	payMethod := "full_prepayment"
	if isFinalCapture {
		payMethod = "full_payment"
	}
	if description == "" {
		description = "Заказ продуктов Северокат"
	}
	return &Receipt{
		FfdVersion: "1.2",
		Phone:      "+79000000000",
		Taxation:   taxation,
		Items: []ReceiptItem{
			{
				Name:            description,
				Price:           amountKopecks,
				Quantity:        1,
				Amount:          amountKopecks,
				Tax:             "none",
				PaymentMethod:   payMethod,
				PaymentObject:   "commodity",
				MeasurementUnit: "pc",
			},
		},
	}
}

func (c *Client) InitHold(orderID string, amountRub float64, description string, receipt *Receipt) (string, string, string, error) {
	amountKopecks := int64(math.Round(amountRub * 100))

	if c.IsMock() {
		mockID := fmt.Sprintf("mock_pay_%s", orderID)
		payURL := fmt.Sprintf("%s/api/v1/payments/mock/pay?order_id=%s&payment_id=%s", c.publicURL, orderID, mockID)
		return mockID, payURL, "authorized", nil
	}

	finalReceipt := c.ensureReceipt(receipt, description, amountKopecks, false)

	payload := map[string]any{
		"TerminalKey":     c.terminalKey,
		"Amount":          amountKopecks,
		"OrderId":         orderID,
		"Description":     description,
		"PayType":         "T",
		"NotificationURL": fmt.Sprintf("%s/api/v1/payments/tbank/webhook", c.publicURL),
		"Receipt":         finalReceipt,
	}
	payload["Token"] = c.sign(payload)

	respMap, err := c.post("/Init", payload)
	if err != nil {
		return "", "", "", err
	}

	return fmt.Sprintf("%v", respMap["PaymentId"]), fmt.Sprintf("%v", respMap["PaymentURL"]), "pending", nil
}

func (c *Client) ConfirmCapture(paymentID string, finalAmountRub float64, receipt *Receipt) error {
	if paymentID == "" || c.IsMock() {
		return nil
	}
	amountKopecks := int64(math.Round(finalAmountRub * 100))
	finalReceipt := c.ensureReceipt(receipt, "Оплата заказа Северокат", amountKopecks, true)

	payload := map[string]any{
		"TerminalKey": c.terminalKey,
		"PaymentId":   paymentID,
		"Amount":      amountKopecks,
		"Receipt":     finalReceipt,
	}
	payload["Token"] = c.sign(payload)

	_, err := c.post("/Confirm", payload)
	return err
}

func (c *Client) InitHoldWithReceipt(
	orderID string,
	amountRub float64,
	description string,
	customerPhone string,
	lines []OrderReceiptLine,
) (string, string, string, error) {
	receipt := c.buildReceiptFromLines(customerPhone, lines, false)
	return c.InitHold(orderID, amountRub, description, receipt)
}

func (c *Client) ConfirmCaptureWithReceipt(
	paymentID string,
	finalAmountRub float64,
	customerPhone string,
	lines []OrderReceiptLine,
) error {
	receipt := c.buildReceiptFromLines(customerPhone, lines, true)
	return c.ConfirmCapture(paymentID, finalAmountRub, receipt)
}

func (c *Client) buildReceiptFromLines(customerPhone string, lines []OrderReceiptLine, isFinal bool) *Receipt {
	if len(lines) == 0 {
		return nil
	}
	items := make([]ReceiptItem, 0, len(lines))
	for _, l := range lines {
		if l.Quantity <= 0 {
			continue
		}
		items = append(items, ReceiptItem{
			Name:            l.Name,
			Price:           int64(math.Round(l.UnitPrice * 100)),
			Quantity:        float64(l.Quantity),
			Amount:          int64(math.Round(l.TotalAmount * 100)),
			Tax:             "none",
			MeasurementUnit: "pc",
		})
	}
	return c.BuildReceipt(customerPhone, items, isFinal)
}

func (c *Client) CancelHold(paymentID string, amountRub float64) error {
	if paymentID == "" || c.IsMock() {
		return nil
	}
	amountKopecks := int64(math.Round(amountRub * 100))
	payload := map[string]any{
		"TerminalKey": c.terminalKey,
		"PaymentId":   paymentID,
		"Amount":      amountKopecks,
	}
	payload["Token"] = c.sign(payload)

	_, err := c.post("/Cancel", payload)
	return err
}

func (c *Client) VerifyWebhookToken(data map[string]any) bool {
	if c.IsMock() {
		return true
	}
	incomingToken, ok := data["Token"].(string)
	if !ok || incomingToken == "" {
		return false
	}
	expected := c.sign(data)
	return incomingToken == expected
}

func (c *Client) sign(params map[string]any) string {
	filtered := make(map[string]string, len(params)+1)
	for k, v := range params {
		if k == "Token" || k == "DATA" || k == "Receipt" || v == nil {
			continue
		}
		switch val := v.(type) {
		case string:
			filtered[k] = val
		case bool:
			filtered[k] = strconv.FormatBool(val)
		case float64:
			filtered[k] = strconv.FormatInt(int64(val), 10)
		case int64:
			filtered[k] = strconv.FormatInt(val, 10)
		case int:
			filtered[k] = strconv.Itoa(val)
		default:
			filtered[k] = fmt.Sprintf("%v", val)
		}
	}
	filtered["Password"] = c.password

	keys := make([]string, 0, len(filtered))
	for k := range filtered {
		keys = append(keys, k)
	}
	sort.Strings(keys)

	var buf bytes.Buffer
	for _, k := range keys {
		buf.WriteString(filtered[k])
	}
	sum := sha256.Sum256(buf.Bytes())
	return hex.EncodeToString(sum[:])
}

func (c *Client) post(path string, payload map[string]any) (map[string]any, error) {
	body, err := json.Marshal(payload)
	if err != nil {
		return nil, err
	}
	fmt.Printf("[TBANK REQ %s]: %s\n", path, string(body))

	req, err := http.NewRequest(http.MethodPost, apiBase+path, bytes.NewReader(body))
	if err != nil {
		return nil, err
	}
	req.Header.Set("Content-Type", "application/json")

	resp, err := c.httpClient.Do(req)
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()

	raw, _ := io.ReadAll(resp.Body)
	var res map[string]any
	if err := json.Unmarshal(raw, &res); err != nil {
		snippet := string(raw)
		if len(snippet) > 160 {
			snippet = snippet[:160]
		}
		return nil, fmt.Errorf("tbank decode error (HTTP %d): %s", resp.StatusCode, snippet)
	}
	if success, ok := res["Success"].(bool); ok && !success {
		return nil, fmt.Errorf("tbank api error (%v): %v (%v)", res["ErrorCode"], res["Message"], res["Details"])
	}
	return res, nil
}
