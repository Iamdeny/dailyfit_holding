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

const apiBase = "https://tinkoff.ru"

type Client struct {
	mode        string
	terminalKey string
	password    string
	publicURL   string
	httpClient  *http.Client
}

func NewClient(mode, terminalKey, password, publicURL string) *Client {
	if mode == "" {
		mode = "mock"
	}
	return &Client{
		mode:        mode,
		terminalKey: terminalKey,
		password:    password,
		publicURL:   publicURL,
		httpClient:  &http.Client{Timeout: 15 * time.Second},
	}
}

func (c *Client) IsMock() bool {
	return c.mode != "tbank" || c.terminalKey == "" || c.password == ""
}

type InitResult struct {
	PaymentID  string
	PaymentURL string
	Status     string
}

// InitHold инициирует двухстадийный платёж (PayType: "T" — заморозка средств)
func (c *Client) InitHoldResult(orderID string, amountRub float64, description string) (*InitResult, error) {
	amountKopecks := int64(math.Round(amountRub * 100))

	if c.IsMock() {
		mockID := fmt.Sprintf("mock_pay_%s", orderID)
		return &InitResult{
			PaymentID:  mockID,
			PaymentURL: fmt.Sprintf("%s/api/v1/payments/mock/pay?order_id=%s&payment_id=%s", c.publicURL, orderID, mockID),
			Status:     "authorized",
		}, nil
	}

	payload := map[string]any{
		"TerminalKey":     c.terminalKey,
		"Amount":          amountKopecks,
		"OrderId":         orderID,
		"Description":     description,
		"PayType":         "T",
		"NotificationURL": fmt.Sprintf("%s/api/v1/payments/tbank/webhook", c.publicURL),
	}
	payload["Token"] = c.sign(payload)

	respMap, err := c.post("/Init", payload)
	if err != nil {
		return nil, err
	}

	return &InitResult{
		PaymentID:  fmt.Sprintf("%v", respMap["PaymentId"]),
		PaymentURL: fmt.Sprintf("%v", respMap["PaymentURL"]),
		Status:     "pending",
	}, nil
}

// ConfirmCapture списывает финальную сумму (меньшую или равную холду) после сборки заказа
func (c *Client) ConfirmCapture(paymentID string, finalAmountRub float64) error {
	if paymentID == "" || c.IsMock() {
		return nil
	}
	amountKopecks := int64(math.Round(finalAmountRub * 100))
	payload := map[string]any{
		"TerminalKey": c.terminalKey,
		"PaymentId":   paymentID,
		"Amount":      amountKopecks,
	}
	payload["Token"] = c.sign(payload)

	_, err := c.post("/Confirm", payload)
	return err
}

// CancelHold отменяет холд или оформляет возврат при полной отмене заказа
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

// VerifyWebhookToken проверяет подпись входящего вебхука от Т-Банка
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
		return nil, fmt.Errorf("tbank decode error: %w", err)
	}
	if success, ok := res["Success"].(bool); ok && !success {
		return nil, fmt.Errorf("tbank api error (%v): %v", res["ErrorCode"], res["Message"])
	}
	return res, nil
}

func (c *Client) InitHold(orderID string, amountRub float64, description string) (string, string, string, error) {
	res, err := c.InitHoldResult(orderID, amountRub, description)
	if err != nil {
		return "", "", "", err
	}
	return res.PaymentID, res.PaymentURL, res.Status, nil
}