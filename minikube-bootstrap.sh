#!/bin/bash

set -e 

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color


# Logging utility functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

command_exists() {
	command -v "$1" >/dev/null 2>&1
}

# Function to detect OS
detect_os() {
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        echo "linux"
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        echo "darwin"
    else
        echo "unsupported"
    fi
}

# minikube install functions
minikube_install() {
	local os=$(detect_os)
	local arch=$(uname -m)
	

	case $arch in 
		x86_64) arch="amd64" ;;
		arm64|aarch64) arch="arm64" ;;
		*) log_error "Unsupported architecture: $arch";  exit 1 ;;
	esac
	if command_exists curl; then 
		log_info "Installing minikube for $os-$arch..."
		case $os in 
			linux)
				curl -LO "https://storage.googleapis.com/minikube/releases/latest/minikube-linux-$arch"
				sudo install "minikube-linux-$arch" /usr/local/bin/minikube
				rm "minikube-linux-$arch"
				;;
			darwin)
				curl -LO "https://storage.googleapis.com/minikube/releases/latest/minikube-darwin-$arch"
				sudo install "minikube-darwin-$arch" /usr/local/bin/minikube
				rm "minikube-darwin-$arch"
				;;
			*)
				log_error "Unsupported OS: $os"
				exit 1
				;;
		esac
	else 
		log_error "Curl command is not installed. please install and rerun setup again."
		exit 1
	fi
	log_success "minikube installed successfully"
	return 0
}

homebrew_minikube_install() {
	if ! command_exists brew; then 
		log_error "homebrew is not installed. Please install homebrew first."
		return 1 
	fi 

	log_info "Installing minikube and kubectl via homebrew..."
	brew install minikube kubectl 
	log_success "minikube and kubectl installed via homebrew"
}

verify_minikube_install() {
	log_info "Checking if minikube is installed..."
	if command_exists minikube; then 
		log_success "minikube is installed at $(which minikube). Version: $(minikube version --short)"
		return 0
	else 
		log_warning "minikube is not installed."
		echo -n "Do you want to install minikube? (y/n): "
		read -r choice
		if [[ $choice =~ ^[Yy]$ ]]; then
			echo "How do you want to install minikube?"
			echo "1. Binary install (recommended)"
			echo "2. Homebrew install (MacOS/Linux with homebrew)"
			echo "Enter your choice [1-2]: "
			read -r install_choice

			case $install_choice in 
				1) 
					minikube_install ;;
				2) 
					homebrew_minikube_install ;;
				*) 
					log_error "Invalid choice. Exiting." 
					exit 1 ;;
			esac 
		else 
			log_error "Minikube installation cancel by user." 
			exit 1
		fi
	fi  
}

# kubectl install functions 
verify_kubectl_install() {
    local os=$(detect_os)
    local arch=$(uname -m)
    
    case $arch in
        x86_64) arch="amd64" ;;
        arm64|aarch64) arch="arm64" ;;
        *) log_error "Unsupported architecture: $arch"; exit 1 ;;
    esac
	if command_exists kubectl; then 
		log_success "Kubectl is installed in your system. Skipping installation."
	else
		if command_exists curl; then 
			echo -n "Do you want to install kubectl? (y/n): "
			read -r choice
			if [[ $choice =~ ^[Yy]$ ]]; then
				log_info "Installing kubectl for $os-$arch..."
				
				local kubectl_version=$(curl -L -s https://dl.k8s.io/release/stable.txt)
				
				case $os in
					linux|darwin)
						curl -LO "https://dl.k8s.io/release/$kubectl_version/bin/$os/$arch/kubectl"
						sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
						rm kubectl
						;;
					*)
						log_error "Unsupported OS: $os"
						exit 1
						;;
				esac
				log_success "kubectl installed successfully"
				return 0
			else
				log_error "Kubectl installation cancelled. kubectl is required for kubernetes operation."
				exit 1
			fi
		else
			log_error "Curl command not found! Please install curl and rerun setup again."
			return 1
		fi
	fi
}

check_docker_status() {
	log_info "Checking prerequisites..."
	#Check if docker is up and running
	if command_exists docker; then 
		if docker info >/dev/null 2>&1; then 
			log_success "Docker is installed and running.."
		else
			log_error "Docker is installed but not running. Please start Docker."
			exit 1
		fi 
	else 
		log_error "Docker is not installed. Please install docker first." 
		log_info "Visit https://docs.docker.com/get-docker/"
		exit 1
	fi 
}

reset_cluster_environment() {
	if minikube status 2>/dev/null | grep -q "Running"; then 
		log_warning "Minikube lab environment is running!"
		echo -n  "Do you want to reset current session? (y/n): "
		read -r choice 
		if [[ $choice =~ ^[Yy]$ ]]; then 
			log_info "Stopping current minikube session.."
			minikube stop 
			log_info "Deleting minikube cluster..."
			minikube delete 
			log_success "Lab environment reset completed."
			return 0 
		else 
			log_info "Reset cancelled. Keeping current session."
			return 1
		fi
	else 
		log_info "No running minikube cluster found. Proceeding with fresh setup."
		#clean up any stopped clusters
		if minikube status >/dev/null 2>&1; then 
			log_info "Cleaning up existing stopped cluster..."
			minikube delete
		fi 
	return 0 
	fi
}

setup_cluster_environment() {
	echo ""
    echo "CKA Environment Setup Options:"
    echo "=============================="
    echo "1. Default cluster setup (4 CPUs, 8GB RAM, 3 nodes) - Recommended"
    echo "2. Customize cluster setup"
    echo ""
    echo -n "Select your choice (1-2): "
    read -r choice
	case $choice in  
		1) 
			log_info "Using default CKA cluster setup..."
			default_cluster_setup
			;;
		2) 
			log_info "Custom CKA cluster configuration:"
			custom_cluster_setup
			;;
		*) 
			log_error "Invalid choice! Please select 1 or 2."
			return 1 
			;;
	esac
}

enable_addons_and_setup_nodes() {
	local node_count=${1:-3}
	# Enable addons
    log_info "Enabling necessary addons..."
    minikube addons enable ingress
    minikube addons enable ingress-dns
    minikube addons enable storage-provisioner
    minikube addons enable default-storageclass
    minikube addons enable volumesnapshots
    minikube addons enable csi-hostpath-driver
    minikube addons enable metrics-server
    
    log_success "Addons enabled successfully"
	if (( node_count > 1 )); then 
		log_info "Labeling nodes for scheduling practice..."
		kubectl label nodes minikube node-role.kubernetes.io/control-plane='' --overwrite
		
		#label worker nodes based on actual node count
		for ((i=2; i <= node_count; i++)); do 
			local node_name="minikube-m$(printf "%02d" $i)"
			if kubectl get nodes $node_name >/dev/null 2>&1; then 
				kubectl label nodes "$node_name" node-role.kubernetes.io/worker=worker --overwrite 
				kubectl label nodes "$node_name" node-type=worker --overwrite 
			fi 
		done

		kubectl label nodes minikube node-type=master --overwrite 
		log_success "Node labels applied"
	else 
		log_info "Single node cluster - skipping worker node labels"
	fi 
}

default_cluster_setup() {
	local default_cpu=4
	local default_memory=8
	if ! validate_system_resources "${default_cpu}" "${default_memory}"; then
		log_error "System resource validation failed"
		return 1
	else
		minikube start \
			--driver=docker \
			--cpus=4 \
			--memory=8192 \
			--disk-size=40gb \
			--kubernetes-version=v1.28.0 \
			--nodes=3 \
			--container-runtime=containerd \
			--feature-gates="EphemeralContainers=true" \
			--extra-config=apiserver.runtime-config=api/all=true
		
		if [ $? -eq 0 ]; then 
			log_success "Multi-node cluster started successfully"
			enable_addons_and_setup_nodes 3
			# Export cluster config for use in other functions
			export CLUSTER_CPU=4
			export CLUSTER_MEMORY=8
		else 
			log_error "Failed to start cluster"
			return 1 
		fi 
	fi
}

custom_cluster_setup() {
	local cpu_choice ram_choice node_choice 

	# CPU selection 
	while true; do 
		echo ""
		echo -n "Select CPU amount (min 2 - max 6): "
		read -r cpu_choice 

		if [[ ! $cpu_choice =~ ^[0-9]+$ ]]; then 
			log_warning "Please enter a valid number!"
			continue 
		fi 
		if (( cpu_choice >= 2 && cpu_choice <= 6 )); then 
			break
		else 
			log_warning "Please select a value between 2 and 6!" 
		fi  
	done 

	# Memory selection 
	while true; do 
		echo ""
		echo -n "Select RAM amount (min 4 - max 16): "
		read -r ram_choice 

		if [[ ! $ram_choice =~ ^[0-9]+$ ]]; then 
			log_warning "Please enter a valid number!"
			continue 
		fi 
		if (( ram_choice >= 4 && ram_choice <= 16 )); then 
			break
		else 
			log_warning "Please select a value between 4 and 16!" 
		fi  
	done 
	## Node selection 
	while true; do 
		echo ""
		echo -n "Select NODE amount (min 1 - max 4): "
		read -r node_choice 

		if [[ ! $node_choice =~ ^[0-9]+$ ]]; then 
			log_warning "Please enter a valid number!"
			continue 
		fi 
		if (( node_choice >= 1 && node_choice <= 4 )); then 
			break
		else 
			log_warning "Please select a value between 1 and 4!" 
		fi  
	done 

	## Verify configuration setup
	echo ""
	echo "Selected configuration:"
	echo "======================="
	echo "CPUs: $cpu_choice"
	echo "Memory: ${ram_choice}GB"
	echo "Nodes: $node_choice"
	echo ""
	echo "Proceed with this configuration? (y/n): "
	read -r confirmation 
	if [[ $confirmation =~ ^[Yy]$ ]]; then 
		log_info "Starting custom cluster setup..."
		customize_cluster_setup "${cpu_choice}" "${ram_choice}" "${node_choice}"
	else 
		log_info "Setup cancelled. Returning to main menu."
		return 1 
	fi 
}

customize_cluster_setup() {
	local cpu=$1 
	local memory=$2 
	local nodes=$3

	if ! validate_system_resources "${cpu}" "${memory}"; then
		log_error "System resource validation failed"
		return 1
	else
		local memory_mb=$(( memory * 1024 ))

		log_info "Starting custom cluster setup with ${cpu} CPUs, ${memory}GB RAM, ${nodes} nodes..."
		minikube start \
			--driver=docker \
			--cpus="${cpu}" \
			--memory="${memory_mb}" \
			--disk-size=40gb \
			--nodes="${nodes}" \
			--container-runtime=containerd \
			#--feature-gates="EphemeralContainers=true" \
			#--extra-config=apiserver.runtime-config="api/all=true"
		
		if [ $? -eq 0 ]; then 
			log_success "Custom cluster started successfully"
			enable_addons_and_setup_nodes "$nodes"
			# Export cluster config for use in other functions
			export CLUSTER_CPU=$cpu
			export CLUSTER_MEMORY=$memory
		else 
			log_error "Failed to start a cluster"
			return 1 
		fi 
	fi
}

validate_system_resources() {
	local requested_cpu=$1
	local requested_memory=$2 

	log_info "Validating system resources..."

	if [[ $(uname) == "Linux" ]]; then 
		# verify cpu resource
		local available_cpu=$(nproc)
		if (( requested_cpu > available_cpu )); then 
			log_warning "Requested CPUs ($requested_cpu) exceed available cores ($available_cpu)"
			echo -n "Continue anyway? (y/n): "
			read -r continue_choice
			if [[ ! $continue_choice =~ ^[Yy]$ ]]; then
				return 1
			fi
		fi
		# verify memory resource
		local available_memory_gb=$(free -g | awk 'NR==2{print $7}')
		local requested_memory_with_buffer=$((requested_memory + 2)) # Add 2GB buffer for system 

		echo "${available_memory_gb}"
		if (( requested_memory_with_buffer > available_memory_gb )); then 
			log_warning "Requested memory (${requested_memory}GB) may not be sufficient."
			log_warning "Available memory: ${available_memory_gb}GB (recommended: ${requested_memory_with_buffer}GB including system overhead)"
			echo -n "Continue anyway? (y/n): "
			read -r continue_choice
			if [[ ! $continue_choice =~ ^[Yy]$ ]]; then 
				return 1 
			fi 
		fi 
	else 
		# os type is darwin (mac)
		#verify cpu resource
		local available_cpu=$(sysctl -n hw.logicalcpu)
		if (( requested_cpu > available_cpu )); then 
			log_warning "Requested CPUs ($requested_cpu) exceed available cores ($available_cpu)"
			echo -n "Continue anyway? (y/n): "
			read -r continue_choice
			if [[ ! $continue_choice =~ ^[Yy]$ ]]; then
				return 1
			fi
		fi
		#verify memory resource
		local page_size=$(pagesize)
		local free_pages=$(vm_stat | grep "Pages free:" | awk '{print $3}' | sed 's/\.//')
		local inactive_pages=$(vm_stat | grep "Pages inactive:" | awk '{print $3}' | sed 's/\.//')
		local speculative_pages=$(vm_stat | grep "Pages speculative:" | awk '{print $3}' | sed 's/\.//')

		local available_bytes=$(( (free_pages + inactive_pages + speculative_pages) * page_size ))
		
		local available_memory_gigabytes=$(( available_bytes / 1024 / 1024 / 1024 ))
		local requested_memory_with_buffer=$(( requested_memory + 2))
		echo $available_memory_gigabytes
		if (( requested_memory > available_memory_gigabytes )); then 
			log_warning "Requested memory (${requested_memory}GB) may not be sufficient."
			log_warning "Available memory: ${available_memory_gigabytes}GB (recommended: ${requested_memory_with_buffer}GB including system overhead)"
			echo -n "Continue anyway? (y/n): "
			read -r continue_choice
			if [[ ! $continue_choice =~ ^[Yy]$ ]]; then 
				return 1 
			fi 
		fi
	fi 
	log_success "Requested ${requested_cpu}CPU and ${requested_memory}GB RAM is available for provisioning."
	return 0
}

# Function to create practice namespaces and resources
setup_practice_resources() {
	local cpu=${1:-4}
	local memory=${2:-8}
    log_info "Creating practice namespaces and resources for ${cpu}CPU/${memory}GB cluster..."
    
    # Create namespaces
    kubectl create namespace production --dry-run=client -o yaml | kubectl apply -f -
    kubectl create namespace staging --dry-run=client -o yaml | kubectl apply -f -
    kubectl create namespace development --dry-run=client -o yaml | kubectl apply -f -
    kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
    
    # Create resource quotas based on cluster resources
    local quota_cpu=$((cpu / 2))  # Use half of available CPU for quota
    local quota_memory=$((memory / 2))  # Use half of available memory for quota
    local quota_memory_gi="${quota_memory}Gi"
    local limit_cpu=$((cpu - 1))  # Leave 1 CPU for system
    local limit_memory=$((memory - 1))  # Leave 1GB for system
    local limit_memory_gi="${limit_memory}Gi"
    
    cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-quota
  namespace: development
spec:
  hard:
    requests.cpu: "${quota_cpu}"
    requests.memory: ${quota_memory_gi}
    limits.cpu: "${limit_cpu}"
    limits.memory: ${limit_memory_gi}
    pods: "10"
    persistentvolumeclaims: "5"
EOF
    
    # Create service accounts for RBAC practice
    kubectl create serviceaccount dev-user -n development --dry-run=client -o yaml | kubectl apply -f -
    kubectl create serviceaccount prod-user -n production --dry-run=client -o yaml | kubectl apply -f -
    
    # Create a custom storage class
    cat <<EOF | kubectl apply -f -
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-ssd
provisioner: k8s.io/minikube-hostpath
parameters:
  type: pd-ssd
allowVolumeExpansion: true
reclaimPolicy: Delete
volumeBindingMode: Immediate
EOF
    
    log_success "Practice resources created with quotas: ${quota_cpu}CPU/${quota_memory_gi} requests, ${limit_cpu}CPU/${limit_memory_gi} limits"
}

# Function to setup kubectl aliases and completion
setup_kubectl_efficiency() {
    log_info "Setting up kubectl efficiency tools..."
	
	local config_file=$(detect_shell_and_setup_aliases)
	local shell_name=$(basename "$SHELL")

    # Create alias file
    cat <<EOF > ~/.kubectl_aliases
# Kubectl aliases for CKA practice
alias k='kubectl'
alias kgp='kubectl get pods'
alias kgs='kubectl get services'
alias kgd='kubectl get deployments'
alias kgn='kubectl get nodes'
alias kgns='kubectl get namespaces'
alias kdp='kubectl describe pod'
alias kds='kubectl describe service'
alias kdd='kubectl describe deployment'
alias kdn='kubectl describe node'
alias kaf='kubectl apply -f'
alias kdel='kubectl delete'
alias klog='kubectl logs'
alias kexec='kubectl exec -it'

# Context and namespace shortcuts
alias kctx='kubectl config current-context'
alias kns='kubectl config set-context --current --namespace'
alias kgetctx='kubectl config get-contexts'

# Quick dry-run and output
alias kdr='kubectl --dry-run=client -o yaml'
alias kgy='kubectl get -o yaml'
alias kgj='kubectl get -o json'
EOF
    
    # Add to shell config if not already there
    if ! grep -q "kubectl_aliases"  "$config_file" 2>/dev/null; then
        echo "source ~/.kubectl_aliases" >> "$config_file"
    fi
    
    # Setup kubectl completion
    if command_exists kubectl; then
		case $shell_name in 
			bash)
				kubectl completion bash > ~/.kubectl_completion
        		if ! grep -q "kubectl_completion" "$config_file" 2>/dev/null; then
            		echo "source ~/.kubectl_completion" >> "$config_file"
        		fi
				;;
			zsh)
				kubectl completion zsh > ~/.kubectl_completion
        		if ! grep -q "kubectl_completion" "$config_file" 2>/dev/null; then
            		echo "source ~/.kubectl_completion" >> "$config_file"
        		fi
				;;
			*)
				log_warning "Shell completion not configured for $shell_name"
				;;
		esac
    fi
    log_success "Kubectl efficiency tools configured"
    log_info "Run 'source $config_file' or restart your terminal to enable aliases"
}

detect_shell_and_setup_aliases() {
	local shell_name=$(basename "$SHELL")
	local config_file=""

	case $shell_name in 
		bash)
			config_file="$HOME/.bashrc"
			;;
		zsh)
			config_file="$HOME/.zshrc"
			;;
		ksh)
			config_file="$HOME/.kshrc"
			;;
		*)
			log_warning "Unsupported shell: $shell_name. Defaulting to .bashrc"
			config_file="$HOME/.bashrc"
			;;
	esac
	echo "$config_file"
}

# Function to display cluster information
display_cluster_info() {
    log_info "Cluster Information:"
    echo "===================="
    echo "Nodes:"
    kubectl get nodes -o wide
    echo ""
    echo "Namespaces:"
    kubectl get namespaces
    echo ""
    echo "Storage Classes:"
    kubectl get storageclass
    echo ""
    log_info "Minikube cluster IP: $(minikube ip)"
    log_info "Dashboard URL: Run 'minikube dashboard' to access"
}

# Function to show menu options
show_menu() {
    echo ""
    echo "Minikube CKA Practice Environment"
    echo "================================="
    echo "1. Full setup (install + configure environment)"
    echo "2. Reset existing environment"
    echo "3. Quick start (start existing cluster)"
    echo "4. Status check"
    echo "5. Exit"
    echo ""
}

# Function for interactive mode
interactive_mode() {
    while true; do
        show_menu
        echo -n "Select an option (1-5): "
        read -r choice
        
        case $choice in
            1)
                full_setup
                ;;
            2)
                if reset_cluster_environment; then
                    log_info "Setting up fresh environment..."
                    setup_cluster_environment
                    # Use environment variables or defaults if available
                    local cpu=${CLUSTER_CPU:-4}
                    local memory=${CLUSTER_MEMORY:-8}
                    setup_practice_resources "$cpu" "$memory"
                    display_cluster_info
                fi
                ;;
            3)
                quick_start
                ;;
            4)
                status_check
                ;;
            5)
                log_info "Goodbye!"
                exit 0
                ;;
            *)
                log_error "Invalid option. Please select 1-5."
                ;;
        esac
        
        echo ""
        echo -n "Press Enter to continue..."
        read -r
    done
}

# Function for full setup
full_setup() {
    log_info "Starting Minikube CKA Practice Environment Bootstrap"
    echo "====================================================="
    
	# Check docker is running 
    check_docker_status
    log_info "docker check completed"
	# check and verify if minikube is already installed. if its not proceed with installation.
	verify_minikube_install
    log_info "minikube_install completed"
    # check and verify if kubectl is already installed. if its not proceed with installation. 
	verify_kubectl_install
    log_info "kubectl install completed"
    
    # Reset environment if needed
    reset_cluster_environment
    log_info "cluster reset completed"
	
    # Setup CKA environment (this will set CLUSTER_CPU and CLUSTER_MEMORY env vars)
    setup_cluster_environment
    log_info "cluster setup completed"
    # Create practice resources using the configured cluster resources
    local cpu=${CLUSTER_CPU:-4}
    local memory=${CLUSTER_MEMORY:-8}
    setup_practice_resources "$cpu" "$memory"
    log_info "setup practice resource completed"
    
    # Setup kubectl efficiency tools
    setup_kubectl_efficiency
    
    # Display cluster info
    display_cluster_info
    
    log_success "CKA practice environment setup completed!"
	echo ""
    echo "Next Steps:"
    echo "1. Run 'source ~/.bashrc' (or your shell config) to enable kubectl aliases"
    echo "2. Verify setup with: kubectl get nodes"
    echo "3. Start practicing with CKA questions"
    echo "4. Access dashboard: minikube dashboard"
}

# Function for quick start
quick_start() {
    if minikube status >/dev/null 2>&1; then
        if minikube status | grep -q "Running"; then
            log_success "Minikube is already running"
            display_cluster_info
        else
            log_info "Starting existing minikube cluster..."
            minikube start
            log_success "Cluster started successfully"
            display_cluster_info
        fi
    else
        log_error "No existing minikube cluster found. Please run full setup first."
        echo -n "Do you want to run full setup now? (y/n): "
        read -r choice
        if [[ $choice =~ ^[Yy]$ ]]; then
            full_setup
        fi
    fi
}

# Function for status check
status_check() {
    log_info "Checking minikube status..."
    
    if command_exists minikube; then
        log_success "minikube is installed: $(minikube version --short)"
        
        if minikube status >/dev/null 2>&1; then
            echo ""
            minikube status
            echo ""
            
            if minikube status | grep -q "Running"; then
                log_info "Cluster is running. Node information:"
                kubectl get nodes -o wide 2>/dev/null || log_warning "kubectl not configured or cluster not accessible"
            fi
        else
            log_warning "No minikube cluster found"
        fi
    else
        log_error "minikube is not installed"
    fi
    
    if command_exists kubectl; then
        log_success "kubectl is installed: $(kubectl version --client --short 2>/dev/null || echo "kubectl installed")"
    else
        log_error "kubectl is not installed"
    fi
}

# Main function
main() {
    # Parse command line arguments
    case "${1:-}" in
        --full-setup|-f)
            full_setup
            ;;
        --reset|-r)
            if reset_cluster_environment; then
                log_info "Setting up fresh environment..."
                setup_cluster_environment
                local cpu=${CLUSTER_CPU:-4}
                local memory=${CLUSTER_MEMORY:-8}
                setup_practice_resources "$cpu" "$memory"
                display_cluster_info
            fi
            ;;
        --quick-start|-q)
            quick_start
            ;;
        --status|-s)
            status_check
            ;;
        --interactive|-i|"")
            interactive_mode
            ;;
        --help|-h)
            echo "Minikube CKA Practice Environment Bootstrap Script"
            echo ""
            echo "Usage: $0 [OPTION]"
            echo ""
            echo "Options:"
            echo "  -f, --full-setup     Run full setup (install + configure)"
            echo "  -r, --reset          Reset existing environment"
            echo "  -q, --quick-start    Start existing cluster"
            echo "  -s, --status         Check current status"
            echo "  -i, --interactive    Interactive mode (default)"
            echo "  -h, --help           Show this help message"
            echo ""
            echo "Examples:"
            echo "  $0                   # Interactive mode"
            echo "  $0 --full-setup      # Run complete setup"
            echo "  $0 --reset           # Reset and recreate environment"
            echo "  $0 --quick-start     # Start existing cluster"
            ;;
        *)
            log_error "Unknown option: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi