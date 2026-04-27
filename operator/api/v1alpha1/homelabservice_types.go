package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

type HomelabServiceSpec struct {
	// Name of the Deployment to monitor
	ServiceName string `json:"serviceName"`
	// Namespace of the Deployment
	Namespace string `json:"namespace"`
	// Seconds before declaring a service degraded (default 120)
	// +optional
	DegradedThresholdSeconds int `json:"degradedThresholdSeconds,omitempty"`
	// Telegram chat ID to send alerts to (requires TELEGRAM_TOKEN env var on operator)
	// +optional
	TelegramChatID string `json:"telegramChatID,omitempty"`
}

type HomelabServiceStatus struct {
	// Phase is one of: Healthy, Degraded, Recovering, Unknown
	Phase string `json:"phase,omitempty"`
	// LastChecked is when the operator last evaluated this service
	LastChecked metav1.Time `json:"lastChecked,omitempty"`
	// RestartCount is how many times the operator has triggered a restart
	RestartCount int `json:"restartCount,omitempty"`
	// Message is a human-readable description of current state
	Message string `json:"message,omitempty"`
}

// +kubebuilder:object:root=true
// +kubebuilder:subresource:status
// +kubebuilder:printcolumn:name="Service",type=string,JSONPath=`.spec.serviceName`
// +kubebuilder:printcolumn:name="Phase",type=string,JSONPath=`.status.phase`
// +kubebuilder:printcolumn:name="Restarts",type=integer,JSONPath=`.status.restartCount`
// +kubebuilder:printcolumn:name="Last Checked",type=date,JSONPath=`.status.lastChecked`

type HomelabService struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	Spec   HomelabServiceSpec   `json:"spec,omitempty"`
	Status HomelabServiceStatus `json:"status,omitempty"`
}

// +kubebuilder:object:root=true

type HomelabServiceList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []HomelabService `json:"items"`
}

func init() {
	SchemeBuilder.Register(&HomelabService{}, &HomelabServiceList{})
}
