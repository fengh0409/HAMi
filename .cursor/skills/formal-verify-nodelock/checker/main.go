/*
Copyright 2026 The HAMi Authors.

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/

// checker calls the real nodelock.LockNode against a fake API server.
package main

import (
	"context"
	"fmt"
	"os"
	"time"

	corev1 "k8s.io/api/core/v1"
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
	"k8s.io/client-go/kubernetes/fake"

	"github.com/Project-HAMi/HAMi/pkg/util/client"
	"github.com/Project-HAMi/HAMi/pkg/util/nodelock"
)

func main() {
	if err := run(); err != nil {
		fmt.Fprintf(os.Stderr, "nodelock check failed: %v\n", err)
		os.Exit(1)
	}
	fmt.Println("nodelock check passed")
}

func run() error {
	nodeName := "verify-lock-node"
	podA := &corev1.Pod{
		ObjectMeta: metav1.ObjectMeta{Name: "holder", Namespace: "default"},
		Status:     corev1.PodStatus{Phase: corev1.PodPending},
	}
	podB := &corev1.Pod{
		ObjectMeta: metav1.ObjectMeta{Name: "challenger", Namespace: "default"},
		Status:     corev1.PodStatus{Phase: corev1.PodPending},
	}
	node := &corev1.Node{ObjectMeta: metav1.ObjectMeta{Name: nodeName}}
	clientset := fake.NewClientset(node, podA.DeepCopy(), podB.DeepCopy())
	client.KubeClient = clientset

	if err := nodelock.LockNode(nodeName, "", podA); err != nil {
		return fmt.Errorf("holder LockNode: %w", err)
	}
	if err := nodelock.LockNode(nodeName, "", podB); err == nil || !nodelock.IsNodeLockContention(err) {
		return fmt.Errorf("live lock: challenger LockNode = %v, want contention", err)
	}
	got, err := clientset.CoreV1().Nodes().Get(context.Background(), nodeName, metav1.GetOptions{})
	if err != nil {
		return err
	}
	_, ns, name, err := nodelock.ParseNodeLock(got.Annotations[nodelock.NodeLockKey])
	if err != nil {
		return err
	}
	if ns != "default" || name != "holder" {
		return fmt.Errorf("live lock owner = %s/%s, want default/holder", ns, name)
	}

	// Expire the lock while the holder is still Pending and allocating.
	expired := time.Now().Add(-nodelock.NodeLockTimeout - time.Minute).Format(time.RFC3339Nano)
	got.Annotations[nodelock.NodeLockKey] = expired + ",default,holder"
	if _, err := clientset.CoreV1().Nodes().Update(context.Background(), got, metav1.UpdateOptions{}); err != nil {
		return err
	}
	podA.Annotations = map[string]string{"hami.io/bind-phase": "allocating"}
	if _, err := clientset.CoreV1().Pods("default").Update(context.Background(), podA, metav1.UpdateOptions{}); err != nil {
		return err
	}
	if err := nodelock.LockNode(nodeName, "", podB); err == nil || !nodelock.IsNodeLockContention(err) {
		return fmt.Errorf("expired waiting lock: challenger LockNode = %v, want contention", err)
	}
	got, err = clientset.CoreV1().Nodes().Get(context.Background(), nodeName, metav1.GetOptions{})
	if err != nil {
		return err
	}
	_, ns, name, err = nodelock.ParseNodeLock(got.Annotations[nodelock.NodeLockKey])
	if err != nil {
		return err
	}
	if ns != "default" || name != "holder" {
		return fmt.Errorf("waiting lock owner = %s/%s, want default/holder", ns, name)
	}
	return nil
}
