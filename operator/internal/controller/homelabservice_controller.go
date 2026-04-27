package controller

import (
	"context"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"strings"
	"time"

	appsv1 "k8s.io/api/apps/v1"
	"k8s.io/apimachinery/pkg/types"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/client"
	"sigs.k8s.io/controller-runtime/pkg/log"

	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/apimachinery/pkg/runtime"

	servicesv1alpha1 "github.com/YOUR_USERNAME/homelab/operator/api/v1alpha1"
)

type HomelabServiceReconciler struct {
	client.Client
	Scheme            *runtime.Scheme
	ReconcileInterval time.Duration
}

func (r *HomelabServiceReconciler) Reconcile(ctx context.Context, req ctrl.Request) (ctrl.Result, error) {
	logger := log.FromContext(ctx)

	var hs servicesv1alpha1.HomelabService
	if err := r.Get(ctx, req.NamespacedName, &hs); err != nil {
		return ctrl.Result{}, client.IgnoreNotFound(err)
	}

	var deploy appsv1.Deployment
	err := r.Get(ctx, types.NamespacedName{
		Name:      hs.Spec.ServiceName,
		Namespace: hs.Spec.Namespace,
	}, &deploy)
	if err != nil {
		hs.Status.Phase = "Unknown"
		hs.Status.Message = fmt.Sprintf("deployment not found: %v", err)
		hs.Status.LastChecked = metav1.Now()
		_ = r.Status().Update(ctx, &hs)
		return ctrl.Result{RequeueAfter: r.ReconcileInterval}, nil
	}

	desired := int32(1)
	if deploy.Spec.Replicas != nil {
		desired = *deploy.Spec.Replicas
	}
	healthy := deploy.Status.ReadyReplicas >= desired

	if !healthy {
		logger.Info("service degraded — triggering rollout restart",
			"service", hs.Spec.ServiceName,
			"namespace", hs.Spec.Namespace,
			"ready", deploy.Status.ReadyReplicas,
			"desired", desired,
		)

		if deploy.Spec.Template.Annotations == nil {
			deploy.Spec.Template.Annotations = map[string]string{}
		}
		deploy.Spec.Template.Annotations["kubectl.kubernetes.io/restartedAt"] = time.Now().Format(time.RFC3339)
		if err := r.Update(ctx, &deploy); err != nil {
			return ctrl.Result{}, err
		}

		hs.Status.Phase = "Recovering"
		hs.Status.RestartCount++
		hs.Status.Message = fmt.Sprintf("restart triggered at %s (%d total)", time.Now().Format(time.RFC3339), hs.Status.RestartCount)

		if hs.Spec.TelegramChatID != "" {
			r.sendTelegramAlert(
				hs.Spec.TelegramChatID,
				fmt.Sprintf("⚠️ *Homelab Alert*\n`%s` in `%s` was degraded and restarted.\nTotal restarts: %d",
					hs.Spec.ServiceName, hs.Spec.Namespace, hs.Status.RestartCount),
			)
		}
	} else {
		if hs.Status.Phase != "Healthy" {
			logger.Info("service recovered", "service", hs.Spec.ServiceName)
			if hs.Spec.TelegramChatID != "" && hs.Status.Phase == "Recovering" {
				r.sendTelegramAlert(hs.Spec.TelegramChatID,
					fmt.Sprintf("✅ *Homelab Alert*\n`%s` in `%s` is healthy again.", hs.Spec.ServiceName, hs.Spec.Namespace))
			}
		}
		hs.Status.Phase = "Healthy"
		hs.Status.Message = ""
	}

	hs.Status.LastChecked = metav1.Now()
	if err := r.Status().Update(ctx, &hs); err != nil {
		return ctrl.Result{}, err
	}

	return ctrl.Result{RequeueAfter: r.ReconcileInterval}, nil
}

func (r *HomelabServiceReconciler) sendTelegramAlert(chatID, message string) {
	token := os.Getenv("TELEGRAM_TOKEN")
	if token == "" {
		return
	}
	apiURL := fmt.Sprintf("https://api.telegram.org/bot%s/sendMessage", token)
	resp, err := http.PostForm(apiURL, url.Values{
		"chat_id":    {chatID},
		"text":       {message},
		"parse_mode": {"Markdown"},
	})
	if err != nil || resp.StatusCode != http.StatusOK {
		_ = strings.NewReader("") // satisfy import
	}
}

func (r *HomelabServiceReconciler) SetupWithManager(mgr ctrl.Manager) error {
	return ctrl.NewControllerManagedBy(mgr).
		For(&servicesv1alpha1.HomelabService{}).
		Complete(r)
}
